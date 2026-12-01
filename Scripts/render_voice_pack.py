"""Render the versioned audition manifest to portable mono PCM WAV clips."""
import argparse
import hashlib
import json
import re
import wave
from pathlib import Path

import numpy as np
import onnxruntime as ort

ASSETS = {
    "kokoro-v1.0.onnx": "7d5df8ecf7d4b1878015a32686053fd0eebe2bc377234608764cc0ef3636a6c5",
    "voices-v1.0.bin": "bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d",
    "config.json": "5abb01e2403b072bf03d04fde160443e209d7a0dad49a423be15196b9b43c17f",
}
SAMPLE_RATE = 24_000


def digest(path):
    checksum = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            checksum.update(block)
    return checksum.hexdigest()


def normalize_ipa(ipa):
    # Kokoro accepts stress and length marks. Its vocabulary has no syllable divider.
    return ipa.replace(".", "").replace("ːː", "ː")


def render(directory, manifest):
    for name, expected in ASSETS.items():
        if digest(directory / name) != expected:
            raise ValueError(f"Unexpected checksum for {name}")
    vocab = json.loads((directory / "config.json").read_text(encoding="utf-8"))["vocab"]
    with np.load(directory / "voices-v1.0.bin", allow_pickle=False) as voices:
        blend = 0.65 * voices["bf_emma"] + 0.35 * voices["af_heart"]
    options = ort.SessionOptions()
    options.intra_op_num_threads = 4
    session = ort.InferenceSession(str(directory / "kokoro-v1.0.onnx"), sess_options=options,
                                   providers=["CPUExecutionProvider"])
    pack = json.loads(manifest.read_text(encoding="utf-8"))
    if pack["schemaVersion"] != 1 or pack["voiceID"] != "elven-audition-v1":
        raise ValueError("Unsupported voice pack")

    for clip in pack["clips"]:
        entry_id = clip["entryID"]
        if not re.fullmatch(r"[0-9]+", entry_id) or clip["file"] != f"{entry_id}.wav":
            raise ValueError(f"Invalid clip path for entry {entry_id!r}")
        phonemes = normalize_ipa(clip["ipa"])
        unknown = set(phonemes).difference(vocab)
        if not 1 <= len(phonemes) <= len(blend) or unknown:
            raise ValueError(f"{clip['word']}: unsupported phonemes {sorted(unknown)}")
        audio, = session.run(["audio"], {
            "tokens": np.array([[0, *(vocab[symbol] for symbol in phonemes), 0]], dtype=np.int64),
            "style": blend[len(phonemes) - 1].astype(np.float32),
            "speed": np.array([0.89], dtype=np.float32),
        })
        if not np.isfinite(audio).all() or audio.size < SAMPLE_RATE // 10 or np.max(np.abs(audio)) < 0.01:
            raise ValueError(f"{clip['word']}: missing or invalid audio")
        # Remove the model's idle padding but keep the quiet consonant edges.
        audible = np.flatnonzero(np.abs(audio) > np.max(np.abs(audio)) * 0.008)
        padding = int(SAMPLE_RATE * 0.075)
        audio = audio[max(0, audible[0] - padding):audible[-1] + padding + 1]
        pcm = np.rint(np.clip(audio, -1, 1) * 32767).astype("<i2")
        with wave.open(str(manifest.with_name(clip["file"])), "wb") as wav:
            wav.setparams((1, 2, SAMPLE_RATE, 0, "NONE", "not compressed"))
            wav.writeframes(pcm.tobytes())
        print(f"{clip['word']}: {len(pcm) / SAMPLE_RATE:.2f}s")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("assets", type=Path)
    parser.add_argument("manifest", type=Path)
    args = parser.parse_args()
    render(args.assets, args.manifest)

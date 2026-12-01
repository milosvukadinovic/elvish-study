import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { readFile } from "node:fs/promises";
import { test } from "node:test";

test("standalone build includes offline dictionary, PCM clips, icons and versioned precache", async () => {
    const root = new URL("../", import.meta.url);
    execFileSync(process.execPath, ["scripts/build.mjs"], { cwd: root });
    const out = new URL("dist/", root);
    const manifest = JSON.parse(await readFile(new URL("manifest.webmanifest", out)));
    assert.equal(manifest.display, "standalone");
    assert.equal(manifest.icons.length, 2);
    const voice = JSON.parse(await readFile(new URL("data/VoicePacks/elven-audition-v1/manifest.json", out)));
    const worker = await readFile(new URL("service-worker.js", out), "utf8");
    assert.match(worker, /elvish-study-[a-f0-9]{16}/u);
    assert.ok(worker.includes("./data/eldamo.json"));
    for (const clip of voice.clips) {
        const relative = `data/VoicePacks/elven-audition-v1/${clip.file}`;
        assert.ok(worker.includes(relative));
        const wav = await readFile(new URL(relative, out));
        assert.equal(wav.toString("ascii", 0, 4), "RIFF");
        assert.equal(wav.toString("ascii", 8, 12), "WAVE");
    }
});

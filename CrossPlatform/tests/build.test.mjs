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
    assert.equal(manifest.icons.length, 3);
    const maskable = manifest.icons.find((icon) => icon.purpose === "maskable");
    assert.equal(maskable?.src, "./icon-maskable-512.png");
    for (const icon of manifest.icons) {
        const png = await readFile(new URL(icon.src, out));
        assert.equal(`${png.readUInt32BE(16)}x${png.readUInt32BE(20)}`, icon.sizes);
    }
    const touchIcon = await readFile(new URL("icon-180.png", out));
    assert.equal(touchIcon.readUInt32BE(16), 180);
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


test("Windows icon has indexed bitmap sizes and a high-resolution PNG", async () => {
    const sizes = [16, 32, 48, 256];
    const icon = await readFile(new URL("../assets/ElvishStudy.ico", import.meta.url));
    assert.equal(icon.readUInt16LE(2), 1);
    assert.equal(icon.readUInt16LE(4), sizes.length);
    let next = 6 + sizes.length * 16;
    for (const [index, size] of sizes.entries()) {
        const row = 6 + 16 * index;
        assert.equal(icon[row] || 256, size);
        assert.equal(icon[row + 1] || 256, size);
        assert.equal(icon.readUInt32LE(row + 12), next);
        const length = icon.readUInt32LE(row + 8);
        if (size === 256) {
            const png = await readFile(new URL("../assets/icon-256.png", import.meta.url));
            assert.deepEqual(icon.subarray(next, next + length), png);
        } else {
            assert.equal(icon.readUInt32LE(next), 40);
            assert.equal(icon.readUInt32LE(next + 4), size);
            assert.equal(icon.readUInt32LE(next + 8), size * 2);
            assert.equal(icon.readUInt16LE(next + 14), 32);
            assert.equal(length, 40 + size * size * 4 + Math.ceil(size / 32) * 4 * size);
        }
        next += length;
    }
    assert.equal(next, icon.length);
});

import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { tmpdir } from "node:os";
import { cp, mkdir, mkdtemp, readFile, rename, rm, writeFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { setTimeout as delay } from "node:timers/promises";

if (process.platform !== "win32" || process.arch !== "x64") {
    throw new Error("The portable Windows build requires a Windows x64 host.");
}
const require = createRequire(import.meta.url);
const runtime = require("electron");
const root = fileURLToPath(new URL("../", import.meta.url));
const output = join(root, "release", "Elvish Study");
await rm(output, { recursive: true, force: true });
await cp(dirname(runtime), output, { recursive: true });
const executable = join(output, "Elvish Study.exe");
await rename(join(output, "electron.exe"), executable);
await rm(join(output, "resources", "default_app.asar"), { force: true });

const app = join(output, "resources", "app");
await mkdir(join(app, "desktop"), { recursive: true });
await cp(join(root, "desktop", "main.cjs"), join(app, "desktop", "main.cjs"));
await cp(join(root, "dist"), join(app, "dist"), { recursive: true });
const version = JSON.parse(await readFile(join(root, "package.json"), "utf8")).version;
const toolURL = "https://github.com/electron/rcedit/releases/download/v2.0.0/rcedit-x64.exe";
const toolSHA256 = "3e7801db1a5edbec91b49a24a094aad776cb4515488ea5a4ca2289c400eade2a";
async function downloadResourceEditor() {
    for (let attempt = 0; attempt < 3; attempt++) {
        const url = new URL(toolURL);
        // Refresh the short-lived GitHub release-asset redirect on every attempt.
        url.searchParams.set("download", String(Date.now()));
        try {
            const response = await fetch(url, { signal: AbortSignal.timeout(30_000) });
            if (!response.ok) throw new Error(`Windows resource editor download failed: ${response.status}`);
            const tool = Buffer.from(await response.arrayBuffer());
            if (createHash("sha256").update(tool).digest("hex") !== toolSHA256) {
                throw new Error("Windows resource editor checksum did not match.");
            }
            return tool;
        } catch (error) {
            if (attempt === 2) throw error;
            await delay(1_000 * (attempt + 1));
        }
    }
}

const tool = await downloadResourceEditor();
const work = await mkdtemp(join(tmpdir(), "elvish-windows-icon-"));
try {
    const editor = join(work, "rcedit.exe");
    await writeFile(editor, tool);
    execFileSync(editor, [executable, "--set-icon", join(root, "assets", "ElvishStudy.ico"),
        "--set-version-string", "ProductName", "Elvish Study",
        "--set-version-string", "FileDescription", "Elvish Study",
        "--set-version-string", "OriginalFilename", "Elvish Study.exe",
        "--set-file-version", version, "--set-product-version", version], { stdio: "inherit" });
} finally {
    await rm(work, { recursive: true, force: true });
}
await writeFile(join(app, "package.json"), JSON.stringify({
    name: "elvish-study", productName: "Elvish Study", version, main: "desktop/main.cjs",
}));
console.log(output);

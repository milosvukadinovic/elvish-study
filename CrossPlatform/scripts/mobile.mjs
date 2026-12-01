import { spawnSync } from "node:child_process";
import { access, copyFile, mkdir, readFile, writeFile } from "node:fs/promises";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("../", import.meta.url));
const platform = process.argv[2];
if (platform !== "ios" && platform !== "android") throw new Error("Choose ios or android.");

function run(script, ...args) {
    const result = spawnSync(process.execPath, [join(root, script), ...args], {
        cwd: root, stdio: "inherit", env: { ...process.env, CI: "true" },
    });
    if (result.error) throw result.error;
    if (result.status !== 0) process.exit(result.status ?? 1);
}

run("scripts/build.mjs");
const native = join(root, platform);
const cap = "node_modules/@capacitor/cli/bin/capacitor";
try { await access(native); }
catch {
    run(cap, "add", platform, ...(platform === "ios" ? ["--packagemanager", "SPM"] : []));
}
run(cap, "sync", platform);

if (platform === "ios") {
    const icons = join(native, "App", "App", "Assets.xcassets", "AppIcon.appiconset");
    await copyFile(join(root, "assets", "icon-1024.png"), join(icons, "ElvishStudy.png"));
    await writeFile(join(icons, "Contents.json"), JSON.stringify({
        images: [{ filename: "ElvishStudy.png", idiom: "universal", platform: "ios", size: "1024x1024" }],
        info: { author: "xcode", version: 1 },
    }, null, 2));
} else {
    const resources = join(native, "app", "src", "main", "res");
    for (const [density, size] of Object.entries({ mdpi: 48, hdpi: 72, xhdpi: 96, xxhdpi: 144, xxxhdpi: 192 })) {
        const directory = join(resources, `mipmap-${density}`);
        await mkdir(directory, { recursive: true });
        for (const name of ["ic_launcher", "ic_launcher_round", "ic_launcher_foreground"]) {
            await copyFile(join(root, "assets", `icon-${size}.png`), join(directory, `${name}.png`));
        }
    }
    const manifest = join(native, "app", "src", "main", "AndroidManifest.xml");
    const xml = await readFile(manifest, "utf8");
    if (!xml.includes("android:allowBackup=\"false\"")) {
        if (!xml.includes("android:allowBackup=\"true\"")) throw new Error("Unexpected Android backup configuration.");
        await writeFile(manifest, xml.replace('android:allowBackup="true"', 'android:allowBackup="false"'));
    }
}

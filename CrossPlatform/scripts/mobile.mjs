import { spawnSync } from "node:child_process";
import { access, copyFile, mkdir, readFile, rm, writeFile } from "node:fs/promises";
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
    const app = join(native, "App", "App");
    const assets = join(app, "Assets.xcassets");
    async function replaceImageSet(name, image, asset, attributes) {
        const directory = join(assets, name);
        const contents = join(directory, "Contents.json");
        const previous = JSON.parse(await readFile(contents, "utf8"));
        for (const item of previous.images) {
            if (item.filename && item.filename !== image && /^[a-zA-Z0-9_@.-]+\.png$/u.test(item.filename)) {
                await rm(join(directory, item.filename), { force: true });
            }
        }
        await copyFile(join(root, "assets", asset), join(directory, image));
        await writeFile(contents, JSON.stringify({
            images: [{ filename: image, idiom: "universal", ...attributes }],
            info: { author: "xcode", version: 1 },
        }, null, 2));
    }
    await replaceImageSet("AppIcon.appiconset", "ElvishStudy.png", "icon-1024.png", { platform: "ios", size: "1024x1024" });
    await replaceImageSet("Splash.imageset", "ElvishSplash.png", "splash-ios.png", {});
    const storyboard = join(app, "Base.lproj", "LaunchScreen.storyboard");
    const launch = await readFile(storyboard, "utf8");
    await writeFile(storyboard, launch.replace('contentMode="scaleAspectFill"', 'contentMode="scaleAspectFit"')
        .replace('<color key="backgroundColor" systemColor="systemBackgroundColor"/>',
            '<color key="backgroundColor" red="0.082" green="0.161" blue="0.133" alpha="1" colorSpace="custom" customColorSpace="sRGB"/>'));
} else {
    const resources = join(native, "app", "src", "main", "res");
    for (const [density, size] of Object.entries({ mdpi: 48, hdpi: 72, xhdpi: 96, xxhdpi: 144, xxxhdpi: 192 })) {
        const directory = join(resources, `mipmap-${density}`);
        await mkdir(directory, { recursive: true });
        for (const name of ["ic_launcher", "ic_launcher_round"]) {
            await copyFile(join(root, "assets", `icon-${size}.png`), join(directory, `${name}.png`));
        }
        await copyFile(join(root, "assets", `foreground-${size * 2.25}.png`),
                       join(directory, "ic_launcher_foreground.png"));
    }
    const adaptive = join(resources, "mipmap-anydpi-v26");
    await mkdir(adaptive, { recursive: true });
    const launcher = `<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/elvish_icon_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
`;
    for (const name of ["ic_launcher.xml", "ic_launcher_round.xml"]) {
        await writeFile(join(adaptive, name), launcher);
    }
    await writeFile(join(resources, "values", "elvish_brand.xml"),
                    '<?xml version="1.0" encoding="utf-8"?><resources><color name="elvish_icon_background">#152922</color></resources>\n');
    const styles = join(resources, "values", "styles.xml");
    const theme = await readFile(styles, "utf8");
    await writeFile(styles, theme.replace('<item name="android:background">@drawable/splash</item>', [
        '<item name="windowSplashScreenBackground">#152922</item>',
        '<item name="windowSplashScreenAnimatedIcon">@mipmap/ic_launcher</item>',
        '<item name="postSplashScreenTheme">@style/AppTheme.NoActionBar</item>',
    ].join("\n        ")));
    const manifest = join(native, "app", "src", "main", "AndroidManifest.xml");
    const xml = await readFile(manifest, "utf8");
    if (!xml.includes("android:allowBackup=\"false\"")) {
        if (!xml.includes("android:allowBackup=\"true\"")) throw new Error("Unexpected Android backup configuration.");
        await writeFile(manifest, xml.replace('android:allowBackup="true"', 'android:allowBackup="false"'));
    }
}

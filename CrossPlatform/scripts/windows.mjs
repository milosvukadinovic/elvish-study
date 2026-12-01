import { cp, mkdir, readFile, rename, rm, writeFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

if (process.platform !== "win32" || process.arch !== "x64") {
    throw new Error("The portable Windows build requires a Windows x64 host.");
}
const require = createRequire(import.meta.url);
const runtime = require("electron");
const root = fileURLToPath(new URL("../", import.meta.url));
const output = join(root, "release", "Elvish Study");
await rm(output, { recursive: true, force: true });
await cp(dirname(runtime), output, { recursive: true });
await rename(join(output, "electron.exe"), join(output, "Elvish Study.exe"));
await rm(join(output, "resources", "default_app.asar"), { force: true });

const app = join(output, "resources", "app");
await mkdir(join(app, "desktop"), { recursive: true });
await cp(join(root, "desktop", "main.cjs"), join(app, "desktop", "main.cjs"));
await cp(join(root, "dist"), join(app, "dist"), { recursive: true });
const version = JSON.parse(await readFile(join(root, "package.json"), "utf8")).version;
await writeFile(join(app, "package.json"), JSON.stringify({
    name: "elvish-study", productName: "Elvish Study", version, main: "desktop/main.cjs",
}));
console.log(output);

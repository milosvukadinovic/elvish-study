import { createHash } from "node:crypto";
import { cp, mkdir, readdir, readFile, rm, writeFile } from "node:fs/promises";
import { join, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("../", import.meta.url));
const resource = process.env.ELVISH_RESOURCE_DIR
    ? resolve(process.env.ELVISH_RESOURCE_DIR)
    : resolve(root, "../Sources/ElvishStudy/Resources");
const out = join(root, "dist");
await rm(out, { recursive: true, force: true });
await mkdir(join(out, "data"), { recursive: true });
await cp(join(root, "src"), out, { recursive: true });
await cp(join(resource, "eldamo.json"), join(out, "data", "eldamo.json"));
await cp(join(resource, "VoicePacks"), join(out, "data", "VoicePacks"), { recursive: true });
for (const file of ["icon-32.png", "icon-180.png", "icon-192.png", "icon-512.png", "icon-maskable-512.png"]) {
    await cp(join(root, "assets", file), join(out, file));
}

const icons = [192, 512].map((size) =>
    ({ src: `./icon-${size}.png`, sizes: `${size}x${size}`, type: "image/png", purpose: "any" }));
icons.push({ src: "./icon-maskable-512.png", sizes: "512x512", type: "image/png", purpose: "maskable" });
await writeFile(join(out, "manifest.webmanifest"), JSON.stringify({
    id: "./", name: "Elvish Study", short_name: "Elvish Study", start_url: "./", scope: "./",
    display: "standalone", background_color: "#f8f6ed", theme_color: "#152922", icons,
}, null, 2));
const files = (await readdir(out, { recursive: true, withFileTypes: true })).filter((entry) => entry.isFile())
    .map((entry) => relative(out, join(entry.parentPath, entry.name)).replaceAll("\\", "/")).sort();
const hash = createHash("sha256");
for (const file of files) hash.update(file).update(await readFile(join(out, file)));
const revision = hash.digest("hex").slice(0, 16);
await writeFile(join(out, "service-worker.js"), `
const CACHE = "elvish-study-${revision}";
const OFFLINE = ${JSON.stringify(["./", ...files.map((file) => `./${file}`)])};
self.addEventListener("install", (event) => event.waitUntil(
    caches.open(CACHE).then((cache) => cache.addAll(OFFLINE))
));
self.addEventListener("activate", (event) => event.waitUntil(
    caches.keys().then((keys) => Promise.all(keys
        .filter((key) => key.startsWith("elvish-study-") && key !== CACHE)
        .map((key) => caches.delete(key))))
        .then(() => self.clients.claim())
));
async function waveRange(response, range) {
    const match = /^bytes=(\\d+)-(\\d*)$/u.exec(range);
    if (!match) return response;
    const data = await response.arrayBuffer();
    const start = Number(match[1]);
    const end = match[2] ? Math.min(Number(match[2]), data.byteLength - 1) : data.byteLength - 1;
    if (start > end || !Number.isSafeInteger(start)) {
        return new Response(null, { status: 416, headers: { "Content-Range": "bytes */" + data.byteLength } });
    }
    return new Response(data.slice(start, end + 1), { status: 206, headers: {
        "Content-Type": "audio/wav",
        "Content-Length": String(end - start + 1),
        "Content-Range": "bytes " + start + "-" + end + "/" + data.byteLength,
        "Accept-Ranges": "bytes",
    } });
}
self.addEventListener("fetch", (event) => {
    const request = event.request;
    if (request.method !== "GET" || new URL(request.url).origin !== self.location.origin) return;
    event.respondWith(caches.open(CACHE).then(async (cache) => {
        const cached = await cache.match(request, { ignoreSearch: true });
        if (cached) {
            const range = request.headers.get("range");
            return range && new URL(request.url).pathname.endsWith(".wav") ? waveRange(cached, range) : cached;
        }
        try { return await fetch(request); }
        catch (error) {
            if (request.mode === "navigate") return await cache.match("./") ?? Response.error();
            return Response.error();
        }
    }));
});
`);
console.log(`Built ${files.length} files (revision ${revision})`);

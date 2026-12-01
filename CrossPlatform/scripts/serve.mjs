import { createReadStream } from "node:fs";
import { stat } from "node:fs/promises";
import { createServer } from "node:http";
import { extname, resolve, sep } from "node:path";
import { fileURLToPath } from "node:url";

const dist = fileURLToPath(new URL("../dist", import.meta.url));
const contentTypes = {
    ".html": "text/html; charset=utf-8", ".css": "text/css; charset=utf-8", ".mjs": "text/javascript; charset=utf-8",
    ".js": "text/javascript; charset=utf-8", ".json": "application/json", ".webmanifest": "application/manifest+json",
    ".png": "image/png", ".wav": "audio/wav",
};
const server = createServer(async (request, response) => {
    try {
        const path = decodeURIComponent(new URL(request.url, "http://localhost").pathname);
        const filename = resolve(dist, "." + (path === "/" ? "/index.html" : path));
        if (!filename.startsWith(dist + sep)) throw new Error("Invalid path");
        const file = await stat(filename);
        if (!file.isFile()) throw new Error("Not a file");
        response.writeHead(200, {
            "Content-Type": contentTypes[extname(filename)] ?? "application/octet-stream",
            "Content-Length": file.size,
            "Cache-Control": "no-cache",
            "X-Content-Type-Options": "nosniff",
        });
        if (request.method === "HEAD") response.end();
        else createReadStream(filename).on("error", () => response.destroy()).pipe(response);
    } catch {
        response.writeHead(404).end("Not found");
    }
});
server.listen(Number(process.env.PORT ?? 4173), "127.0.0.1");

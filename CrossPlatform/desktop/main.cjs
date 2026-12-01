const { app, BrowserWindow, net, protocol, shell, session } = require("electron");
const path = require("node:path");
const { pathToFileURL } = require("node:url");

const scheme = "elvish";
const host = "study";
const origin = `${scheme}://${host}`;
const smokeTest = process.argv.includes("--smoke-test");
const dist = path.join(__dirname, "..", "dist");
const approvedExternal = new Set(["eldamo.org", "www.eldamo.org", "www.tolkienestate.com"]);
const types = new Map([
    [".mjs", "text/javascript; charset=utf-8"],
    [".js", "text/javascript; charset=utf-8"],
    [".json", "application/json"],
    [".webmanifest", "application/manifest+json"],
    [".wav", "audio/wav"],
]);
protocol.registerSchemesAsPrivileged([{ scheme, privileges: {
    standard: true, secure: true, supportFetchAPI: true, stream: true,
} }]);

function openReference(rawURL) {
    try {
        const url = new URL(rawURL);
        if (url.protocol === "https:" && approvedExternal.has(url.hostname)) {
            shell.openExternal(url.href).catch(() => {});
        }
    } catch {
        // Ignore malformed or non-web targets.
    }
}

function createWindow() {
    const window = new BrowserWindow({
        width: 1090, height: 750, minWidth: 420, minHeight: 480, show: !smokeTest,
        backgroundColor: "#f8f6ed", autoHideMenuBar: true,
        icon: path.join(dist, "icon-512.png"),
        webPreferences: {
            nodeIntegration: false,
            contextIsolation: true,
            sandbox: true,
            webSecurity: true,
            devTools: !app.isPackaged,
        },
    });
    window.webContents.setWindowOpenHandler(({ url }) => {
        openReference(url);
        return { action: "deny" };
    });
    window.webContents.on("will-navigate", (event) => event.preventDefault());
    window.loadURL(origin + "/index.html").then(async () => {
        if (!smokeTest) return;
        const ready = await window.webContents.executeJavaScript(`
            new Promise((resolve) => {
                const deadline = Date.now() + 10000;
                const interval = setInterval(() => {
                    const count = document.querySelector("#result-count");
                    if (count || Date.now() >= deadline) {
                        clearInterval(interval);
                        resolve(Boolean(count && /entries/.test(count.textContent)));
                    }
                }, 50);
            })
        `);
        app.exit(ready ? 0 : 1);
    }).catch((error) => {
        console.error("Elvish Study could not open", error.message);
        app.exit(1);
    });
    if (smokeTest) setTimeout(() => app.exit(1), 15000).unref();
}

app.whenReady().then(() => {
    app.setAppUserModelId("app.elvishstudy.desktop");
    session.defaultSession.setPermissionRequestHandler((_contents, _permission, callback) => callback(false));
    session.defaultSession.setPermissionCheckHandler(() => false);
    protocol.handle(scheme, async (request) => {
        try {
            const url = new URL(request.url);
            if (url.hostname !== host || !["HEAD", "GET"].includes(request.method)) throw new Error("Invalid request");
            const pathname = decodeURIComponent(url.pathname === "/" ? "/index.html" : url.pathname);
            const file = path.resolve(dist, "." + pathname);
            if (!file.startsWith(dist + path.sep)) throw new Error("Invalid path");
            const response = await net.fetch(pathToFileURL(file).href, { method: request.method });
            const contentType = types.get(path.extname(file));
            if (!contentType) return response;
            const headers = new Headers(response.headers);
            headers.set("Content-Type", contentType);
            return new Response(response.body, { status: response.status, headers });
        } catch {
            return new Response("Not found", { status: 404 });
        }
    });
    createWindow();
    app.on("activate", () => { if (!BrowserWindow.getAllWindows().length) createWindow(); });
});
app.on("window-all-closed", () => { if (process.platform !== "darwin") app.quit(); });

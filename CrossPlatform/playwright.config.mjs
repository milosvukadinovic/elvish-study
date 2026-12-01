import { defineConfig, devices } from "@playwright/test";

export default defineConfig({
    testDir: "./tests",
    testMatch: "**/*.spec.mjs",
    use: { baseURL: "http://127.0.0.1:4173", trace: "retain-on-failure" },
    projects: [
        { name: "desktop", use: { ...devices["Desktop Chrome"] } },
        { name: "android-layout", use: { ...devices["Pixel 7"] } },
        { name: "iphone-layout", use: { ...devices["iPhone 13"] } },
    ],
    webServer: {
        command: "npm run build && npm run serve",
        url: "http://127.0.0.1:4173",
        reuseExistingServer: !process.env.CI,
    },
});

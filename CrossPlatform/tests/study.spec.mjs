import { test, expect } from "@playwright/test";
import { readFile } from "node:fs/promises";

test.beforeEach(async ({ page }) => {
    await page.goto("/");
    await expect(page.getByRole("heading", { name: "Dictionary" })).toBeVisible();
});

test("dictionary waits for submit, shows provenance, audio and persistent bookmarks", async ({ page }) => {
    const search = page.getByRole("searchbox", { name: "Dictionary search" });
    const count = page.locator("#result-count");
    await expect(count).toBeVisible();
    const initial = await count.textContent();
    await search.fill("lome");
    await expect(count).toHaveText(initial);
    await search.press("Enter");
    await expect(count).not.toHaveText(initial);
    await page.getByRole("button", { name: /^lómë night/u }).first().click();
    const dialog = page.getByRole("dialog");
    await expect(dialog.getByText(/Tolkien-attested/u)).toBeVisible();
    const audio = page.waitForResponse((response) => response.url().endsWith("/2401626913.wav"));
    await dialog.getByRole("button", { name: "Play voice audition" }).click();
    expect((await audio).status()).toBeLessThan(400);
    await dialog.getByRole("button", { name: "Close" }).click();
    await page.getByRole("button", { name: "Bookmark lómë", exact: true }).first().click();
    await page.reload();
    await page.getByRole("checkbox", { name: "Saved only" }).check();
    await expect(page.getByRole("button", { name: "Bookmark lómë", exact: true })).toHaveAttribute("aria-pressed", "true");
});

test("learn, read, and write retain progress and drafts", async ({ page }) => {
    await page.getByLabel("Study language").selectOption("Sindarin");
    const nav = page.getByRole("navigation");
    await nav.getByRole("button", { name: "Learn" }).click();
    await page.getByRole("region", { name: "Noun plurals" }).getByRole("button", { name: "mellyn", exact: true }).click();
    await expect(page.getByText("Correct. Lesson completed.")).toBeVisible();
    await page.getByRole("button", { name: "Flashcards" }).click();
    await expect(page.getByText("3 due")).toBeVisible();
    await page.getByRole("button", { name: "Reveal answer" }).click();
    await page.getByRole("button", { name: "Remembered" }).click();
    await expect(page.getByText("2 due")).toBeVisible();
    await nav.getByRole("button", { name: "Read" }).click();
    await page.getByLabel("Sindarin passage").fill("mellyn zzzzx");
    await page.getByRole("button", { name: "Analyze passage" }).click();
    await expect(page.getByText(/mellon ·/u).first()).toBeVisible();
    await expect(page.getByText("Unresolved")).toBeVisible();
    await nav.getByRole("button", { name: "Write" }).click();
    await page.getByRole("button", { name: "New draft" }).click();
    await page.getByLabel("Title").fill("A letter");
    await page.getByLabel("Format").selectOption("Letter");
    await page.getByLabel("Elvish draft").fill("mellon");
    await page.reload();
    await nav.getByRole("button", { name: "Write" }).click();
    await expect(page.getByLabel("Title")).toHaveValue("A letter");
    await expect(page.getByLabel("Format")).toHaveValue("Letter");
    await expect(page.getByLabel("Elvish draft")).toHaveValue("mellon");
});

test("offline reload retains dictionary and audition audio", async ({ page, context }) => {
    await page.evaluate(async () => {
        await navigator.serviceWorker.ready;
        if (!navigator.serviceWorker.controller) {
            await new Promise((resolve) => navigator.serviceWorker.addEventListener("controllerchange", resolve, { once: true }));
        }
    });
    await context.setOffline(true);
    await page.reload();
    await expect(page.getByRole("heading", { name: "Dictionary" })).toBeVisible();
    await page.getByRole("navigation").getByRole("button", { name: "Learn" }).click();
    await page.getByRole("button", { name: "Pronunciation" }).click();
    await page.evaluate(() => {
        const NativeAudio = window.Audio;
        window.Audio = function (url) {
            window.auditionTestAudio = new NativeAudio(url);
            return window.auditionTestAudio;
        };
    });
    await page.getByRole("button", { name: "Play elen", exact: true }).click();
    await expect.poll(() => page.evaluate(() => window.auditionTestAudio?.currentTime ?? 0)).toBeGreaterThan(0.05);
    const range = await page.evaluate(async () => {
        const response = await fetch("./data/VoicePacks/elven-audition-v1/1319998893.wav", {
            headers: { Range: "bytes=0-3" },
        });
        return [response.status, await response.text()];
    });
    expect(range).toEqual([206, "RIFF"]);
});


test("desktop export preserves accented text", async ({ page }, testInfo) => {
    test.skip(testInfo.project.name !== "desktop", "Mobile export uses a platform share sheet.");
    await page.getByRole("navigation").getByRole("button", { name: "Write" }).click();
    await page.getByRole("button", { name: "New draft" }).click();
    await page.getByLabel("Title").fill("Starlight");
    await page.getByLabel("Elvish draft").fill("elen síla");
    const download = page.waitForEvent("download");
    await page.getByRole("button", { name: "Export text", exact: true }).click();
    const file = await download;
    expect(file.suggestedFilename()).toBe("Starlight.txt");
    expect(await readFile(await file.path(), "utf8")).toBe("elen síla");
});

test("documented plural opens the same bookmarkable entry from search and Read", async ({ page }) => {
    await page.getByLabel("Study language").selectOption("Sindarin");
    const search = page.getByRole("searchbox", { name: "Dictionary search" });
    await search.fill("mellyn");
    await search.press("Enter");
    await page.getByRole("button", { name: /mellon friend mellyn · plural/u }).first().click();
    const dialog = page.getByRole("dialog");
    await expect(dialog.getByRole("heading", { name: "mellon" })).toBeVisible();
    await expect(dialog.getByRole("paragraph").filter({ hasText: /mellyn · plural · PE17/u })).toBeVisible();
    await dialog.getByRole("button", { name: "Close" }).click();
    const nav = page.getByRole("navigation");
    await nav.getByRole("button", { name: "Read" }).click();
    await page.getByLabel("Sindarin passage").fill("mellyn");
    await page.getByRole("button", { name: "Analyze passage" }).click();
    await page.getByRole("button", { name: "mellon", exact: true }).first().click();
    await expect(dialog.getByRole("heading", { name: "mellon" })).toBeVisible();
    await dialog.getByRole("button", { name: "Bookmark mellon" }).click();
    await expect(dialog.getByRole("button", { name: "Bookmark mellon" })).toHaveAttribute("aria-pressed", "true");
    await dialog.getByRole("button", { name: "Close" }).click();
    await nav.getByRole("button", { name: "Dictionary" }).click();
    await page.getByRole("checkbox", { name: "Saved only" }).check();
    await expect(page.getByRole("button", { name: "Bookmark mellon" })).toHaveAttribute("aria-pressed", "true");
});

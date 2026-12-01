import { test, expect } from "@playwright/test";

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
    const audio = page.waitForResponse((response) => response.url().endsWith("/1319998893.wav"));
    await page.getByRole("button", { name: "Play elen", exact: true }).click();
    expect((await audio).fromServiceWorker()).toBe(true);
});

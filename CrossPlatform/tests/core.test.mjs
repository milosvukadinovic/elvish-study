import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { resolve } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { createLexicon, draftExport, loadState, normalize, review, saveState } from "../src/core.mjs";

const resources = process.env.ELVISH_RESOURCE_DIR ?? fileURLToPath(new URL("../../Sources/ElvishStudy/Resources/", import.meta.url));
const lexicon = createLexicon(
    JSON.parse(await readFile(resolve(resources, "eldamo.json"))),
    JSON.parse(await readFile(resolve(resources, "VoicePacks/elven-audition-v1/manifest.json"))),
);

test("search handles accents, provenance, historical toggles and bookmarks", () => {
    assert.equal(normalize("LÓMË"), "lome");
    const results = lexicon.search({ language: "Quenya", query: "lome" });
    assert.equal(results[0].page, "2401626913");
    assert.ok(results.every((entry) => !entry.historical && entry.language === "Quenya"));
    const attested = lexicon.search({ language: "Quenya", origin: "Tolkien-attested", historical: true });
    assert.ok(attested.some((entry) => entry.historical));
    assert.ok(attested.every((entry) => entry.origin === "Tolkien-attested"));
    const saved = lexicon.search({ language: "Sindarin", saved: new Set(["2401626913", "60902367"]) });
    assert.deepEqual(saved.map((entry) => entry.page), ["60902367"]);
    assert.ok(lexicon.search({ language: "Quenya", theme: results[0].theme }).some((entry) => entry.page === results[0].page));
});

test("reading resolves the documented Sindarin plural and leaves unknown text unresolved", () => {
    const { tokens } = lexicon.read("Sindarin", "mellyn. zzzzx");
    assert.ok(tokens[0].matches.some(({ entry, form }) => entry.word === "mellon" && form?.grammar === "plural"));
    assert.deepEqual(tokens[1].matches, []);
    assert.equal(lexicon.read("Quenya", "mellyn").tokens[0].matches.length, 0);
});

test("phrase assistance only returns matching attested phrases", () => {
    assert.ok(lexicon.phrases("Quenya", "A star shines on the hour of our meeting!").some((entry) => entry.page === "2420229959"));
    assert.deepEqual(lexicon.phrases("Quenya", "the clouds are like calculators"), []);
});

test("bundled audition clips map to entries and use safe WAV paths", () => {
    assert.equal(lexicon.clips.size, 11);
    assert.deepEqual(new Set([...lexicon.clips.values()].map((clip) => clip.language)), new Set(["Quenya", "Sindarin"]));
    assert.equal(lexicon.clips.get("3005081253").word, "galadh");
});

test("local state survives round-trip and recovers from broken storage and reviews", () => {
    const records = new Map();
    const store = { getItem: (key) => records.get(key), setItem: (key, value) => records.set(key, value) };
    assert.equal(loadState(store).language, "Quenya");
    const draft = { id: "one", title: "Greetings", language: "Sindarin", kind: "Letter", english: "friend",
        text: "mellon", sources: ["2964964287"] };
    saveState(store, { language: "Sindarin", saved: ["2964964287"], drafts: [draft], reviews: { arbitrary: true } });
    assert.deepEqual(loadState(store).drafts, [draft]);
    assert.deepEqual(loadState(store).reviews, {});
    records.set("elvish-study-v1", "{");
    assert.deepEqual(loadState(store).drafts, []);
    assert.deepEqual(loadState({ getItem() { throw Error("Storage unavailable"); } }).saved, []);
    assert.equal(draftExport(draft), "mellon");
    assert.match(draftExport(draft, true), /word-2964964287\.html/u);
});

test("review scheduling persists success intervals and short retries", () => {
    assert.deepEqual(review(undefined, false, 1_000), { streak: 0, due: 61_000 });
    assert.deepEqual(review({ streak: 1 }, true, 1_000), { streak: 2, due: 259_201_000 });
    assert.deepEqual(review({ streak: 6 }, true, 0), { streak: 6, due: 60 * 86_400_000 });
});

test("dictionary matches documented spelling variants with provenance and keeps search filters", () => {
    const find = (options) => lexicon.search({ language: "Sindarin", query: "MELLYN", ...options });
    const match = find().find((entry) => entry.page === "2964964287");
    assert.equal(match?.word, "mellon");
    assert.equal(match?.matchedForm.grammar, "plural");
    assert.match(match?.matchedForm.citation, /^PE17\//u);
    assert.ok(!find({ origin: "Community coinage" }).some((entry) => entry.page === match.page));
    assert.ok(!find({ includeForms: false }).some((entry) => entry.page === match.page));
    assert.ok(!find({ language: "Quenya" }).some((entry) => entry.page === match.page));
    assert.equal(lexicon.search({ language: "Quenya", query: "eleni" }).find((entry) => entry.page === "1319998893")?.matchedForm.grammar, "plural");
});

export const LANGUAGES = ["Quenya", "Sindarin"];
export const FORMATS = ["Freeform", "Letter", "Phrase", "Poem"];
export const ORIGINS = ["Tolkien-attested", "Community reconstruction", "Community coinage", "Unverified"];
const contemporary = new Set(["Late Quenya", "Sindarin", "Neo-Quenya", "Neo-Sindarin"]);

export function normalize(text) {
    return text.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase().replaceAll("’", "'");
}

export function words(text) {
    return text.match(/[\p{L}\p{M}]+(?:['’][\p{L}\p{M}]*)*/gu) ?? [];
}

const spelling = (text) => normalize(text.replace(/[⁰¹²³⁴⁵⁶⁷⁸⁹]+$/u, "").replace(/['’]$/u, ""));

export function createLexicon(data, voicePack) {
    if (!Array.isArray(data.entries) || data.entries.length === 0 || voicePack.schemaVersion !== 1) {
        throw new Error("Bundled dictionary format is unsupported");
    }
    const byID = new Map();
    const formsByLanguage = new Map(LANGUAGES.map((language) => [language, new Map()]));
    const phraseByLanguage = new Map(LANGUAGES.map((language) => [language, { en: new Map(), el: new Map() }]));
    const entries = data.entries.map((entry) => {
        const indexed = {
            ...entry,
            key: spelling(entry.word),
            english: normalize(entry.meaning),
            search: normalize([entry.word, entry.meaning, entry.category].join(" ")),
            historical: !contemporary.has(entry.period),
        };
        byID.set(entry.page, indexed);
        const forms = formsByLanguage.get(entry.language);
        if (!indexed.historical && !/[-⚠]/u.test(entry.mark) && forms) {
            const add = (term, form) => {
                const key = spelling(term);
                if (!forms.has(key)) forms.set(key, []);
                forms.get(key).push({ entry: indexed, form });
            };
            add(entry.word, null);
            for (const form of entry.forms ?? []) add(form.word, form);
            if (entry.speech === "phrase" && entry.origin === ORIGINS[0]) {
                const phraseIndex = phraseByLanguage.get(entry.language);
                for (const [direction, value] of [["en", entry.meaning], ["el", entry.word]]) {
                    const key = words(normalize(value)).join(" ");
                    if (!phraseIndex[direction].has(key)) phraseIndex[direction].set(key, []);
                    phraseIndex[direction].get(key).push(indexed);
                }
            }
        }
        return indexed;
    });
    const clips = new Map(voicePack.clips.filter((clip) => {
        const entry = byID.get(clip.entryID);
        return entry?.word === clip.word && entry.language === clip.language
            && /^\d+\.wav$/u.test(clip.file) && clip.file === `${clip.entryID}.wav`;
    }).map((clip) => [clip.entryID, clip]));

    return {
        entries,
        byID,
        clips,
        version: data.version,
        themes: [...new Set(entries.map((entry) => entry.theme))].sort(),
        search({ language, query = "", theme = "", origin = "", historical = false, saved, includeForms = true }) {
            const terms = words(normalize(query));
            const exact = spelling(query.trim());
            const documented = new Map();
            if (includeForms && terms.length === 1 && spelling(terms[0]) === exact) {
                for (const { entry, form } of formsByLanguage.get(language)?.get(exact) ?? []) {
                    if (form && entry.key !== exact && !documented.has(entry.page)) documented.set(entry.page, form);
                }
            }
            const matches = entries.filter((entry) => entry.language === language
                && (historical || !entry.historical || saved?.has(entry.page))
                && (!saved || saved.has(entry.page))
                && (!theme || entry.theme === theme)
                && (!origin || entry.origin === origin)
                && (documented.has(entry.page) || terms.every((term) => entry.search.includes(term))));
            if (!terms.length) return matches;
            const rank = (entry) => entry.key === exact ? 0 : documented.has(entry.page) ? 1
                : (entry.english === exact ? 2 : 3) + (entry.origin === ORIGINS[0] ? 0 : 2);
            return matches.sort((a, b) => rank(a) - rank(b) || a.word.localeCompare(b.word))
                .map((entry) => documented.has(entry.page) ? { ...entry, matchedForm: documented.get(entry.page) } : entry);
        },
        read(language, text) {
            const seen = new Set();
            const phrases = [text, ...text.split(/\r?\n/u)].flatMap((line) => {
                const key = words(normalize(line)).join(" ");
                return phraseByLanguage.get(language)?.el.get(key) ?? [];
            }).filter((entry) => !seen.has(entry.page) && seen.add(entry.page));
            return {
                phrases,
                tokens: words(text).slice(0, 300).map((word) => {
                    const matches = formsByLanguage.get(language)?.get(spelling(word)) ?? [];
                    const unique = new Map();
                    for (const match of matches) {
                        const key = [match.entry.page, match.form?.grammar, match.form?.gloss].join("/");
                        if (!unique.has(key)) unique.set(key, match);
                    }
                    return { word, matches: [...unique.values()].slice(0, 6) };
                }),
            };
        },
        phrases(language, text) {
            return phraseByLanguage.get(language)?.en.get(words(normalize(text)).join(" ")) ?? [];
        },
    };
}

export function loadState(store) {
    const initial = { language: LANGUAGES[0], saved: [], drafts: [], reviews: {}, completed: [] };
    try {
        const state = JSON.parse(store.getItem("elvish-study-v1"));
        if (!state || typeof state !== "object") return initial;
        return {
            language: LANGUAGES.includes(state.language) ? state.language : initial.language,
            saved: Array.isArray(state.saved) ? [...new Set(state.saved.filter((id) => /^\d+$/u.test(id)))] : [],
            drafts: Array.isArray(state.drafts) ? state.drafts.filter((draft) => draft && typeof draft.id === "string"
                && LANGUAGES.includes(draft.language) && FORMATS.includes(draft.kind)
                && ["title", "english", "text"].every((key) => typeof draft[key] === "string")) : [],
            reviews: state.reviews && typeof state.reviews === "object" && !Array.isArray(state.reviews)
                ? Object.fromEntries(Object.entries(state.reviews).filter(([key, value]) =>
                    /^\d+\/(?:en|el)$/u.test(key) && Number.isFinite(value?.due) && Number.isInteger(value?.streak)
                    && value.streak >= 0 && value.streak <= 6)) : {},
            completed: Array.isArray(state.completed) ? state.completed.filter((id) => typeof id === "string") : [],
        };
    } catch {
        return initial;
    }
}

export function saveState(store, state) {
    store.setItem("elvish-study-v1", JSON.stringify(state));
}

export function review(record, remembered, now = Date.now()) {
    const streak = remembered ? Math.min((record?.streak ?? 0) + 1, 6) : 0;
    const interval = streak ? [1, 3, 7, 14, 30, 60][streak - 1] * 86_400_000 : 60_000;
    return { streak, due: now + interval };
}

export function draftExport(draft, includeSources = false) {
    if (!includeSources || !draft.sources?.length) return draft.text;
    const sources = draft.sources.filter((id) => /^\d+$/u.test(id));
    return sources.length
        ? `${draft.text}\n\nDictionary sources\n${sources.map((id) => `https://eldamo.org/content/words/word-${id}.html`).join("\n")}\n`
        : draft.text;
}

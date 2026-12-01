import { createLexicon, draftExport, FORMATS, LANGUAGES, loadState, normalize, ORIGINS, review, saveState } from "./core.mjs";
import { examples, lessons, starters } from "./content.mjs";

const main = document.querySelector("#main");
const nav = document.querySelector("#nav");
const languagePicker = document.querySelector("#language");
const status = document.querySelector("#notice");
const data = "./data/";
const voicePath = `${data}VoicePacks/elven-audition-v1/`;
let state = loadState({
    getItem: (...args) => localStorage.getItem(...args),
});
let lexicon;
let page = "Dictionary";
let learn = "Lessons";
let filters = { query: "", theme: "", origin: "", historical: false, onlySaved: false };
let searchLimit = 50;
let currentDraft = state.drafts[0]?.id;
let passage = "";
let reading = null;
let flash = { revealed: false, english: false, saved: false };
let activeAudio;
let noticeTimer;

function el(tag, attrs = {}, ...children) {
    const element = document.createElement(tag);
    for (const [key, value] of Object.entries(attrs)) {
        if (value === undefined || value === false) continue;
        if (key === "on") {
            for (const [event, handler] of Object.entries(value)) element.addEventListener(event, handler);
        } else if (key === "checked" || key === "value") {
            element[key] = value;
        } else {
            element.setAttribute(key, value === true ? "" : String(value));
        }
    }
    element.append(...children.flat(Infinity).filter((child) => child !== undefined && child !== null && child !== false));
    return element;
}
const button = (text, click, attrs = {}) => el("button", { type: "button", on: { click }, ...attrs }, text);
const muted = (text) => el("p", { class: "muted" }, text);
const section = (title, ...content) => el("section", { class: "card", "aria-label": title }, el("h2", {}, title), ...content);
const source = (id, text = "Source in Eldamo") => /^\d+$/u.test(id)
    ? el("a", { href: `https://eldamo.org/content/words/word-${id}.html`, target: "_blank", rel: "noopener noreferrer" }, text)
    : null;

function tell(message) {
    clearTimeout(noticeTimer);
    status.textContent = message;
    status.hidden = false;
    noticeTimer = setTimeout(() => { status.hidden = true; }, 3500);
}

function persist() {
    try { saveState(localStorage, state); }
    catch { tell("Local storage is unavailable. Export your draft to keep a copy."); }
}

function select(label, values, current, update, labelOf = (value) => value) {
    const options = el("select", { "aria-label": label, on: { change: (e) => update(e.target.value) } },
        values.map((value) => el("option", { value }, labelOf(value))));
    options.value = current;
    return el("label", {}, label, options);
}

function check(label, checked, update) {
    return el("label", { class: "check" }, el("input", { type: "checkbox", checked,
        on: { change: (event) => update(event.target.checked) } }), label);
}

function play(clip) {
    activeAudio?.pause();
    activeAudio = new Audio(voicePath + clip.file);
    activeAudio.play().catch(() => tell("The pronunciation clip couldn’t play."));
}

function changePage(next) {
    activeAudio?.pause();
    page = next;
    render();
    main.focus();
}

function render() {
    nav.replaceChildren(...[["Dictionary", "▤"], ["Learn", "◇"], ["Read", "≋"], ["Write", "✎"]].map(([title, icon]) =>
        el("button", { type: "button", "aria-current": title === page ? "page" : undefined,
            on: { click: () => changePage(title) } }, el("span", { class: "icon", "aria-hidden": "true" }, icon), title)));
    const views = { Dictionary: dictionary, Learn: learning, Read: reader, Write: writer };
    main.replaceChildren(el("h1", {}, page), views[page]());
}

function bookmark(entry, control) {
    const saved = state.saved.includes(entry.page);
    state.saved = saved ? state.saved.filter((id) => id !== entry.page) : [...state.saved, entry.page];
    persist();
    control.setAttribute("aria-pressed", String(!saved));
    control.textContent = saved ? "Save" : "Saved";
    control.classList.toggle("saved", !saved);

}

function dictionary() {
    const input = el("input", { type: "search", "aria-label": "Dictionary search",
        placeholder: "Elvish or English", value: filters.query, maxlength: 140 });
    const results = el("div", { class: "stack", "aria-live": "polite" });
    let request = 0;
    function update() {
        const now = ++request;
        results.setAttribute("aria-busy", "true");
        results.replaceChildren(muted("Searching…"));
        setTimeout(() => {
            if (now !== request || !results.isConnected) return;
            const matches = lexicon.search({ ...filters, language: state.language,
                saved: filters.onlySaved ? new Set(state.saved) : undefined });
            if (!filters.query && !filters.theme && !filters.origin && !filters.onlySaved && !filters.historical) {
                const examples = starters[state.language];
                matches.sort((first, second) => {
                    const rank = (entry) => {
                        const index = examples.indexOf(entry.page);
                        return index >= 0 ? index : lexicon.clips.has(entry.page) ? examples.length : examples.length + 1;
                    };
                    return rank(first) - rank(second);
                });
            }
            const rows = matches.slice(0, searchLimit).map((entry) => {
                const saved = state.saved.includes(entry.page);
                return el("li", { class: "card result" },
                    button("", () => detail(entry, entry.matchedForm, update), { class: "word" }),
                    button(saved ? "Saved" : "Save", (event) => {
                        bookmark(entry, event.currentTarget);
                        if (filters.onlySaved) update();
                    },
                        { "aria-pressed": String(saved), class: saved ? "saved" : undefined,
                            "aria-label": `Bookmark ${entry.word}` }));
            });
            rows.forEach((row, index) => {
                const entry = matches[index];
                row.firstChild.append(el("strong", {}, entry.word), el("span", {}, entry.meaning),
                    ...(entry.matchedForm ? [el("small", {}, matchedFormText(entry.matchedForm))] : []),
                    el("small", {}, `${entry.period} · ${entry.origin}`));
            });
            results.replaceChildren(el("p", { class: "muted", id: "result-count" }, `${matches.length.toLocaleString()} entries`),
                rows.length ? el("ul", { class: "results" }, rows) : muted("No matching words."),
                ...(matches.length > searchLimit ? [button("Show more", () => { searchLimit += 50; update(); })] : []),
                el("small", {}, el("a", { href: "https://eldamo.org/", target: "_blank", rel: "noopener noreferrer" },
                    `Eldamo ${lexicon.version} by Paul Strack · CC BY 4.0`)));
            results.removeAttribute("aria-busy");
        }, 0);
    }
    function filter(key, value) {
        filters[key] = value;
        searchLimit = 50;
        update();
    }
    update();
    return el("div", { class: "stack" },
        el("form", { class: "row search", on: { submit: (event) => { event.preventDefault(); filter("query", input.value.trim()); } } },
            input, el("button", { type: "submit", class: "primary" }, "Search")),
        el("div", { class: "row filters" },
            select("Theme", ["", ...lexicon.themes], filters.theme, (value) => filter("theme", value), (value) => value || "All themes"),
            select("Origin", ["", ...ORIGINS], filters.origin, (value) => filter("origin", value), (value) => value || "All origins"),
            check("Historical forms", filters.historical, (value) => filter("historical", value)),
            check("Saved only", filters.onlySaved, (value) => filter("onlySaved", value))),
        results);
}

function matchedFormText(form) {
    return `${form.word} · ${form.grammar}`;
}

function detail(entry, form = null, refresh) {
    const clip = lexicon.clips.get(entry.page);
    const dialog = el("dialog", { "aria-labelledby": "entry-title" });
    const nativeDialog = typeof dialog.showModal === "function";
    const trigger = document.activeElement;
    const saved = state.saved.includes(entry.page);
    let changed = false;
    function finish() {
        activeAudio?.pause();
        dialog.remove();
        if (changed) refresh?.();
    }
    const close = () => {
        if (nativeDialog) dialog.close();
        else {
            finish();
            trigger?.focus();
        }
    };
    dialog.append(button("Close", close, { class: "close" }),
        el("h2", { id: "entry-title" }, entry.word), el("p", {}, entry.meaning),
        muted(`${entry.period} · ${entry.origin}`),
        form ? el("p", {}, [matchedFormText(form), form.gloss, form.citation].filter(Boolean).join(" · ")) : null,
        button(saved ? "Saved" : "Save", (event) => {
            changed = true;
            bookmark(entry, event.currentTarget);
        }, { "aria-label": `Bookmark ${entry.word}`, "aria-pressed": String(saved), class: saved ? "saved" : undefined }),
        ...(clip ? [el("p", {}, `/${clip.ipa}/`), button("Play voice audition", () => play(clip), { class: "primary" })] : []),
        entry.citations.length ? el("p", {}, entry.citations.join(" · ")) : muted("Source details are available in Eldamo."),
        ...(entry.forms.length ? [el("h3", {}, "Documented forms"), el("ul", {},
            entry.forms.map((form) => el("li", {}, `${form.word} · ${form.grammar} · ${form.citation}`)))] : []),
        source(entry.page));
    dialog.addEventListener("close", finish);
    document.body.append(dialog);
    if (nativeDialog) dialog.showModal();
    else {
        dialog.setAttribute("role", "dialog");
        dialog.setAttribute("open", "");
        dialog.classList.add("legacy-dialog");
        dialog.querySelector("button")?.focus();
    }
}

function learning() {
    const tabs = el("div", { class: "tabs", "aria-label": "Learning activity" }, ["Lessons", "Pronunciation", "Flashcards", "Writing prompts"]
        .map((name) => button(name, () => { activeAudio?.pause(); learn = name; render();
            document.querySelector(".tabs [aria-pressed=true]")?.focus(); }, { "aria-pressed": String(learn === name) })));
    const views = { Lessons: lessonList, Pronunciation: pronunciation, Flashcards: flashcards, "Writing prompts": prompts };
    return el("div", { class: "stack" }, tabs, views[learn]());
}

function lessonList() {
    return el("div", { class: "stack" }, lessons[state.language].map(([id, title, explanation, question, options, answer]) => {
        const feedback = el("p", { role: "status" }, state.completed.includes(id) ? "Completed" : "");
        return section(title, el("p", {}, explanation), el("p", {}, question),
            el("div", { class: "row" }, options.map((option) => button(option, () => {
                if (option === answer) {
                    state.completed = [...new Set([...state.completed, id])];
                    persist();
                    feedback.textContent = "Correct. Lesson completed.";
                } else {
                    feedback.textContent = "Try again.";
                }
            }))), feedback);
    }));
}

function pronunciation() {
    const example = examples[state.language];
    const clips = [...lexicon.clips.values()].filter((clip) => clip.language === state.language);
    const recording = el("div");
    return el("div", { class: "stack" },
        section("Sound guide", el("p", {}, example.guide),
            el("a", { href: example.reference, target: "_blank", rel: "noopener noreferrer" }, "Pronunciation reference")),
        section("Elven voice audition", muted("Offline synthetic samples for listening and repeating."),
            el("ul", { class: "results" }, clips.map((clip) => el("li", { class: "result" },
                el("span", {}, clip.word, " ", el("small", {}, `/${clip.ipa}/`)),
                button(`Play ${clip.word}`, () => play(clip)))))),
        section("Listen to Tolkien", el("p", {}, example.recording),
            button("Load archival recording", (event) => {
                activeAudio?.pause();
                const audio = el("audio", { controls: true, preload: "none", "aria-label": example.recording,
                    src: `https://www.tolkienestate.com/wp-content/uploads/2022/01/${example.audio}.mp3` });
                activeAudio = audio;
                recording.replaceChildren(audio);
                event.currentTarget.hidden = true;
            }), recording,
            el("a", { href: "https://www.tolkienestate.com/audio-visual/audio/", target: "_blank", rel: "noopener noreferrer" },
                "Tolkien Estate recording notes")));
}

function flashcards() {
    const deck = (flash.saved ? state.saved : starters[state.language])
        .map((id) => lexicon.byID.get(id)).filter((entry) => entry?.language === state.language);
    const key = (entry) => `${entry.page}/${flash.english ? "en" : "el"}`;
    const due = deck.filter((entry) => (state.reviews[key(entry)]?.due ?? 0) <= Date.now());
    const card = due[0];
    function grade(remembered) {
        state.reviews[key(card)] = review(state.reviews[key(card)], remembered);
        persist();
        flash.revealed = false;
        render();
    }
    return el("div", { class: "stack" },
        el("div", { class: "row" }, check("English first", flash.english, (value) => {
            flash = { ...flash, english: value, revealed: false }; render();
        }), check("Saved words only", flash.saved, (value) => { flash = { ...flash, saved: value, revealed: false }; render(); })),
        card ? section(flash.english ? card.meaning : card.word,
            muted(`${due.length} due`),
            flash.revealed ? el("div", { class: "stack" },
                el("p", {}, flash.english ? card.word : card.meaning), el("small", {}, card.origin),
                el("div", { class: "row" }, button("Again", () => grade(false)), button("Remembered", () => grade(true), { class: "primary" })))
                : button("Reveal answer", () => { flash.revealed = true; render(); })) :
            section("Flashcards", muted(deck.length ? "You’re caught up." : "Bookmark words in the dictionary to review them here."),
                deck.length ? button("Check for due cards", render) : null));
}

function prompts() {
    return section("Writing prompts", el("ul", {},
        el("li", {}, "Write a greeting for a friend."),
        el("li", {}, "Describe the night sky in a line."),
        el("li", {}, "Draft a short note to someone you miss.")),
        button("Open writing desk", () => changePage("Write"), { class: "primary" }));
}

function reader() {
    const example = examples[state.language];
    const input = el("textarea", { id: "passage", maxlength: 12000, placeholder: "Paste a short passage",
        on: { input: (event) => {
            passage = event.target.value;
            if (reading) {
                reading = null;
                output.replaceChildren(muted("Analyze the passage to update the results."));
            }
        } } });
    input.value = passage;
    const output = el("div", { class: "stack", "aria-live": "polite" });
    function show() {
        output.replaceChildren();
        if (!reading) return;
        if (normalize(passage.trim()) === normalize(example.passage)) {
            output.append(section("Practice gloss", el("p", {}, example.gloss), source(example.entry)));
        }
        for (const phrase of reading.phrases) output.append(section(phrase.word, el("p", {}, phrase.meaning),
            button("Open dictionary entry", () => detail(phrase))));
        for (const { word, matches } of reading.tokens) {
            output.append(el("div", { class: "card wordline" }, el("strong", {}, word), matches.length
                ? el("ul", {}, matches.map(({ entry, form }) => el("li", {}, button(entry.word, () => detail(entry, form), { class: "inline-entry" }),
                    ` · ${form?.gloss || entry.meaning}`,
                    form ? el("small", {}, `${form.grammar} · ${form.citation}`) : null)))
                : el("small", {}, "Unresolved")));
        }
        if (!reading.tokens.length) output.append(muted("Enter a passage to look up its words."));
    }
    show();
    return el("div", { class: "stack" }, el("label", { class: "field", for: "passage" }, `${state.language} passage`, input),
        el("div", { class: "row" }, button("Analyze passage", () => { reading = lexicon.read(state.language, passage); show(); }, { class: "primary" }),
            button("Load practice passage", () => { passage = example.passage; input.value = passage; reading = null; show(); input.focus(); })),
        output);
}

function writer() {
    const draft = state.drafts.find((item) => item.id === currentDraft);
    const side = el("div", { class: "draft-list" }, button("New draft", () => {
        const id = globalThis.crypto?.randomUUID?.() ?? Array.from(crypto.getRandomValues(new Uint32Array(4)), (part) => part.toString(16)).join("-");
        const newDraft = { id, title: "", language: state.language, kind: FORMATS[0], english: "", text: "", sources: [] };
        state.drafts.push(newDraft);
        currentDraft = newDraft.id;
        persist(); render(); document.querySelector("#draft-title")?.focus();
    }, { class: "primary" }),
    state.drafts.map((item) => button(item.title || "Untitled draft", () => { currentDraft = item.id; render(); },
        { "aria-current": item.id === currentDraft ? "true" : undefined })));
    if (!draft) return el("div", { class: "two" }, side, muted("Choose or create a draft."));
    const update = (key, value) => { draft[key] = value; persist(); };
    const title = el("input", { id: "draft-title", value: draft.title, placeholder: "Untitled draft", maxlength: 150,
        on: { input: (event) => { update("title", event.target.value);
            const active = side.querySelector("[aria-current]"); if (active) active.textContent = draft.title || "Untitled draft"; } } });
    const english = el("textarea", { id: "draft-english", maxlength: 10000,
        on: { input: (event) => update("english", event.target.value) } });
    english.value = draft.english;
    const composition = el("textarea", { id: "draft-text", maxlength: 50000,
        on: { input: (event) => update("text", event.target.value) } });
    composition.value = draft.text;
    const suggestions = el("div", { class: "stack", "aria-live": "polite" });
    const vocabulary = el("input", { type: "search", "aria-label": "Draft vocabulary", placeholder: "Find a word to insert", maxlength: 100 });
    function show(entries, empty) {
        suggestions.replaceChildren(...(entries.length ? entries.map((entry) => el("div", { class: "card result" },
            el("div", {}, el("strong", {}, entry.word), el("small", {}, entry.meaning), source(entry.page, entry.origin)),
            button("Insert", () => {
                update("text", `${draft.text}${draft.text && !/\s$/u.test(draft.text) ? " " : ""}${entry.word}`);
                update("sources", [...new Set([...(draft.sources ?? []), entry.page])]);
                composition.value = draft.text;
                tell(`Inserted ${entry.word}.`);
            }))) : [muted(empty)]));
    }
    function saveFile(includeSources) {
        const text = draftExport(draft, includeSources);
        const filename = `${(draft.title || "Elvish draft").replace(/[^\p{L}\p{N} ._-]+/gu, "_").slice(0, 80)}.txt`;
        const blob = new Blob([text], { type: "text/plain" });
        const file = new File([blob], filename, { type: "text/plain" });
        if (navigator.canShare?.({ files: [file] })) {
            navigator.share({ files: [file] }).catch((error) => {
                if (error.name !== "AbortError") tell("Sharing is unavailable. Try copying the draft.");
            });
            return;
        }
        const url = URL.createObjectURL(blob);
        const link = el("a", { href: url, download: filename });
        document.body.append(link); link.click(); link.remove();
        setTimeout(() => URL.revokeObjectURL(url), 1000);
    }
    function copy() {
        if (!navigator.clipboard) { composition.focus(); composition.select(); tell("Select Copy to copy the draft."); return; }
        navigator.clipboard.writeText(draft.text).then(() => tell("Draft copied."), () => {
            composition.focus(); composition.select(); tell("Select Copy to copy the draft.");
        });
    }
    return el("div", { class: "two" }, side, el("div", { class: "stack" },
        el("label", { class: "field", for: "draft-title" }, "Title", title),
        el("div", { class: "row filters" },
            select("Language", LANGUAGES, draft.language, (value) => { update("language", value); suggestions.replaceChildren(); }),
            select("Format", FORMATS, draft.kind, (value) => update("kind", value))),
        el("label", { class: "field", for: "draft-english" }, "English notes", english),
        el("label", { class: "field", for: "draft-text" }, "Elvish draft", composition),
        el("div", { class: "row" }, button("Copy draft", copy), button("Export text", () => saveFile(false)),
            button("Export with sources", () => saveFile(true))),
        el("form", { class: "row search", on: { submit: (event) => {
            event.preventDefault();
            const query = vocabulary.value.trim();
            const matches = query ? lexicon.search({ language: draft.language, query, includeForms: false }).slice(0, 8)
                : state.saved.map((id) => lexicon.byID.get(id)).filter((entry) => entry?.language === draft.language).slice(0, 8);
            show(matches, "No vocabulary matches. Try another word or save words in the dictionary.");
        } } }, vocabulary, el("button", { type: "submit" }, "Find words")),
        button("Match an attested phrase", () => show(lexicon.phrases(draft.language, draft.english),
            "No attested phrase matches this English text. Try a shorter line or search for vocabulary.")), suggestions));
}

async function json(path) {
    const response = await fetch(path);
    if (!response.ok) throw new Error(`Could not load ${path}`);
    return response.json();
}

languagePicker.value = state.language;
languagePicker.disabled = true;
try {
    const [dictionaryData, voiceData] = await Promise.all([json(data + "eldamo.json"), json(voicePath + "manifest.json")]);
    lexicon = createLexicon(dictionaryData, voiceData);
    languagePicker.disabled = false;
    languagePicker.addEventListener("change", (event) => {
        state.language = event.target.value;
        flash.revealed = false;
        reading = null;
        searchLimit = 50;
        activeAudio?.pause();
        persist();
        render();
    });
    render();
} catch {
    main.replaceChildren(el("h1", {}, "The study files couldn’t load"),
        muted("Reopen the app or refresh to retry."), button("Retry", () => location.reload()));
} finally {
    main.removeAttribute("aria-busy");
}
if ("serviceWorker" in navigator && /^https?:$/u.test(location.protocol) && !globalThis.Capacitor?.isNativePlatform?.()) {
    navigator.serviceWorker.register("./service-worker.js").catch(() => {});
}

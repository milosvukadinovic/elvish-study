# Elvish Study

A native macOS app for learning and using Quenya and Sindarin. Look up words, study with exercises and flashcards, read Elvish, and write letters, phrases, poems, or freeform drafts.

## Run

Requires macOS 14 or newer and Swift 6.

```sh
swift run ElvishStudy
```

To build and open a local Mac application bundle:

```sh
./Scripts/build_app.sh
open ".build/Elvish Study.app"
```

The build script ad-hoc signs the bundle for local use.

## Study tools

- **Dictionary** — 14,397 glossed entries. Search Elvish and English by pressing Return or clicking Search, browse themes, filter by origin, and inspect each entry’s historical period, citations, documented forms, and pronunciation when supported. Bookmark vocabulary for review. Historical entries are visible through the historical forms filter.
- **Learn** — Beginner lessons and quizzes for both languages, pronunciation drills and an in-app player for Tolkien Estate recordings, writing prompts, and scheduled flashcards. Each review direction has its own schedule.
- **Read** — Practice with an annotated excerpt or paste your own passage. The reader recognizes dictionary forms and documented inflections or mutations, shows competing analyses, and displays glosses for matching attested phrases.
- **Write** — Keep local drafts and plan them in English. Look up words with sources or ask for a draft suggestion. The assistant can reuse attested phrases, find documented grammatical forms, and apply selected Quenya and Sindarin rules. Unsupported lines show vocabulary choices you can use to revise the prompt or compose manually. Export plain text or include sources collected during writing.

Study data, progress, and drafts stay on the Mac. Citation links open the original references online. Pronunciation guides work offline, and archival audio streams from the Tolkien Estate when you press Play. The player supports pause, five-second rewind, and slower playback. Open a supported dictionary entry to see syllables, stress, and rule-based IPA, and play it with one of two approximate synthetic practice profiles. **Elvish-inspired** prefers an Italian system voice for Quenya, or a Welsh system voice for Sindarin when installed, and uses a British English voice as a fallback. **Classic** uses British English. Both use the same rule-based IPA, and either can play more slowly. Historical entries, multiword phrases, and some ambiguous spellings have no preview. Select the language’s pronunciation button to jump to the guide. The preview rules follow Eldamo’s guides for [Quenya vowels and stress](https://eldamo.org/intro-quenya/eldamo-intro-quenya-02.html), [Quenya consonants](https://eldamo.org/intro-quenya/eldamo-intro-quenya-03.html), and [Sindarin pronunciation](https://eldamo.org/content/words/word-4127298049.html).

The translation engine has finite coverage. Generated forms are labeled, and uncertain input remains visible. The dataset includes glosses and selected forms indexed by Eldamo; original references remain the best place to check wording, interpretation, and context.

## Portable pronunciation audition

Open **Learn → Pronunciation → Elven voice audition** to hear 11 offline samples. An entry included in the audition also plays its bundled clip from the dictionary; **Play system voice** plays the previous macOS rendering for comparison. Other words continue to use system speech.

The same original synthetic voice blend is used for both languages. The preview synthesizes the rule-based phonemes with [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M), an Apache-2.0-licensed model. It approximates Elvish sounds and does not recreate a performer’s voice. This audition is for listening and pronunciation review before generating a larger pack.

The [version 1 voice pack](Sources/ElvishStudy/Resources/VoicePacks/elven-audition-v1) consists of UTF-8 JSON and 24 kHz, mono, 16-bit PCM WAV files. Any platform can read the manifest and play the same clips without a model or system voice. Match clips using the Eldamo entry ID, language, word, and IPA so a changed pronunciation does not accidentally play an older clip.

To regenerate the audition, install `numpy==1.26.4` and `onnxruntime==1.19.2` into a Python virtual environment. Place `kokoro-v1.0.onnx` and `voices-v1.0.bin` from the [Kokoro ONNX v1.0 model release](https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.0) and the [Kokoro v1.0 configuration](https://huggingface.co/hexgrad/Kokoro-82M/blob/main/config.json) in a local assets folder. The renderer checks the exact SHA-256 of each input. These model files are only needed for rendering and are not included in the Mac app.

```sh
python Scripts/render_voice_pack.py /path/to/model-assets Sources/ElvishStudy/Resources/VoicePacks/elven-audition-v1/manifest.json
```

## Data attribution

The bundled lexicon is adapted from [Eldamo, by Paul Strack](https://eldamo.org/), version 0.8.14, © 2008–2026 Paul Strack, licensed under [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/). The importer selects glossed entries from Quenya, Sindarin, their historical stages, and the community Neo-Elvish sections. It converts XML into app JSON and derives conservative provenance labels from Eldamo’s notations and citations. The dictionary links to Eldamo’s pages for the underlying citations and community credits.

The [pinned upstream XML](https://raw.githubusercontent.com/pfstrack/eldamo/35c48268993dcab6365c731d7b04883f3166a644/src/data/eldamo-data.xml) has SHA-256 `5f35fdd3a51a7a0f2f055cf7ae740413885e668c92f7370f320795dafec3fa85`. To regenerate the app data:

```sh
python3 Scripts/import_eldamo.py /path/to/eldamo-data.xml Sources/ElvishStudy/Resources/eldamo.json
```

## Tests

With Xcode 16 or newer selected, run `swift test` from the repository root.

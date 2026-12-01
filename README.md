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


## Platform builds and downloads

Elvish Study is currently a **private platform preview**. Repository collaborators can open the [Platform builds workflow](https://github.com/milosvukadinovic/elvish-study/actions/workflows/platforms.yml), choose a successful run, and download its artifacts. A maintainer can also run that workflow on `main` with `publish_preview` enabled to create a private prerelease with SHA-256 checksums. The workflow waits for all checks and platform builds before creating that release.

| Platform | Preview artifact | How to use it |
| --- | --- | --- |
| Windows x64 | `Elvish-Study-Windows-x64.zip` | Extract the inner ZIP and open `Elvish Study.exe` from the extracted folder. The preview wrapper is unsigned. |
| Android | `Elvish-Study-Android-preview.apk` | Sideload on an Android 7.0 or newer test device. This uses a debug signing key. The unsigned `.aab` is for release preparation. |
| iPhone and iPad | `Elvish-Study-iOS-Simulator.zip` | Unzip on a Mac and install `App.app` in a compatible Xcode simulator. Physical devices require an Apple-signed build. |
| macOS | `Elvish-Study-macOS.zip` | Unzip and open the app on macOS 14 or newer. This is an ad-hoc-signed local preview. |
| Browser | `Elvish-Study-Web` | Serve the built files over HTTPS. A supported browser can install it from its app menu and use the cached study material offline after the first load. |

The shared interface includes offline dictionary and source filters, bookmarks, lessons, flashcards, documented-form lookup, draft editing, and the portable audition. In all builds, search for a documented inflection such as Sindarin `mellyn` or Quenya `eleni` to find its dictionary headword and source. In Read, select an analyzed headword to open its entry and bookmark it for review. Its English-to-Elvish assistance searches for exact attested phrases and offers dictionary lookup. The native Mac app also includes its existing grammar patterns and system speech.

### Build the shared interface locally

Requires Node.js 22 or newer. The CI uses Node.js 24.

```sh
cd CrossPlatform
npm ci
npm test
npm run build
npm run serve
```

Open `http://127.0.0.1:4173`. For end-to-end tests, run `npx playwright install chromium webkit` and `npm run test:e2e`. To run the Electron shell locally, use `npm run desktop`. On Windows x64, `npm run package:windows` builds the portable directory under `CrossPlatform/release`.

For Android, install JDK 21 and Android SDK API 36, run `npm run mobile:prepare -- android`, then run `./gradlew assembleDebug bundleRelease` in the generated `android` directory. On Windows use `gradlew.bat`. For iPhone or iPad, use Xcode 26 or newer and run `npm run mobile:prepare -- ios`. Open the generated `ios/App/App.xcodeproj` to select the simulator or configure your own signing team. The native directories are generated locally and ignored by Git.

### App branding

Elvish Study uses an original gold book-and-leaf mark. Packaging applies it to the Mac Dock and Finder, the Windows executable and taskbar, the iOS and Android home screens and launch screens, and the installable web app. Android includes a separate adaptive foreground and supports themed launchers. The web build provides distinct browser, Apple touch, and maskable install icons.

Generate the assets from the repository root on macOS:

```sh
swift CrossPlatform/scripts/draw-icon.swift CrossPlatform/assets Sources/ElvishStudy/Resources/Brand
```

The Mac packaging script builds the Retina `.icns` and adds it to the bundle. The Windows packager embeds the icon and display metadata with a pinned, checksum-verified [rcedit](https://github.com/electron/rcedit/releases/tag/v2.0.0) executable downloaded at build time. The preview builds use preview signing and packaging.

### Privacy and release requirements

The apps bundle the dictionary and voice audition. Drafts, bookmarks, and review progress are stored in local app or browser storage. The app has no accounts, analytics, or server-side storage. Requests go to the Tolkien Estate when you load archival audio and to source sites when you choose a citation. No draft audio, prompts, or text are sent to a service. Device backup behavior can depend on platform settings. Export important drafts before clearing app data.

Run `python3 Scripts/check_repository.py` from the repository root to check tracked files and Git history for common credential patterns and sensitive filenames. The check prints locations and categories only. It does not replace review for private information that does not match a known credential format. Signing material, local settings, model weights, and generated build outputs are excluded from Git. The workflow uses a read-only token for builds and grants release write access only in the explicitly requested preview job.

Public production distribution still requires device testing, a Windows signing certificate or signing service, an Apple distribution account for TestFlight or the App Store, an Android upload key and Play Console account for Google Play, and a public distribution destination. Keep signing material in the relevant account or private secret store. A private GitHub release can only be downloaded by people with access to the repository.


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

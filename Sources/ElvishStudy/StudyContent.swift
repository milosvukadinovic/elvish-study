import Foundation

enum Language: String, CaseIterable, Codable, Identifiable {
    case quenya = "Quenya", sindarin = "Sindarin"
    var id: Self { self }
}

enum Origin: String, CaseIterable, Codable {
    case attested = "Tolkien-attested"
    case reconstruction = "Community reconstruction"
    case coinage = "Community coinage"
    case unverified = "Unverified"
}

struct WordForm: Decodable, Hashable {
    let word: String
    let grammar: String
    let citation: String
    let gloss: String
}

struct Entry: Decodable, Identifiable {
    let language: Language
    let period: String
    let word: String
    let meaning: String
    let theme: String
    let category: String
    let origin: Origin
    let speech: String
    let citations: [String]
    let page: String
    let mark: String
    let forms: [WordForm]

    var id: String { page }
    var legacyID: String { "\(language.rawValue)/\(word)" }
    var source: URL { URL(string: "https://eldamo.org/content/words/word-\(page).html")! }
    var historical: Bool { !["Late Quenya", "Sindarin", "Neo-Quenya", "Neo-Sindarin"].contains(period) }
    var suitableForSuggestions: Bool { !historical && !mark.contains("⚠") && !mark.contains("-") }

    var speechLabel: String {
        let labels = ["n": "Noun", "vb": "Verb", "adj": "Adjective", "adv": "Adverb",
                      "pron": "Pronoun", "prep": "Preposition", "phrase": "Phrase",
                      "conj": "Conjunction", "interj": "Interjection", "suf": "Suffix", "pref": "Prefix"]
        return speech.split(separator: " ").map { labels[String($0)] ?? String($0) }.joined(separator: " / ")
    }

    static let all = Lexicon.shared.entries

    static func search(language: Language, query: String) async -> [Entry] {
        let work = Task.detached(priority: .userInitiated) {
            guard !Task.isCancelled else { return [Entry]() }
            return Entry.all.entries(for: language, matching: query)
        }
        return await withTaskCancellationHandler {
            await work.value
        } onCancel: {
            work.cancel()
        }
    }
}

struct AnalysisMatch: Identifiable {
    let entry: Entry
    let form: WordForm?
    var id: String { "\(entry.id)/\(form?.citation ?? "headword")" }
}

struct Lexicon {
    private struct Payload: Decodable {
        let version: String
        let entries: [Entry]
    }

    static let shared: Lexicon = {
        let packagedURL = Bundle.main.resourceURL?
            .appendingPathComponent("ElvishStudy_ElvishStudy.bundle/eldamo.json")
        let url = packagedURL.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }
            ?? Bundle.module.url(forResource: "eldamo", withExtension: "json")
        guard let url,
              let data = try? Data(contentsOf: url),
              let payload = try? JSONDecoder().decode(Payload.self, from: data) else {
            return Lexicon(entries: [], version: "")
        }
        return Lexicon(entries: payload.entries, version: payload.version)
    }()

    let entries: [Entry]
    let version: String
    private let forms: [Language: [String: [AnalysisMatch]]]
    private let phrases: [Language: [Entry]]

    init(entries: [Entry], version: String) {
        self.entries = entries
        self.version = version
        var forms: [Language: [String: [AnalysisMatch]]] = [:]
        var phrases: [Language: [Entry]] = [:]
        for entry in entries where entry.suitableForSuggestions {
            forms[entry.language, default: [:]][lookupKey(entry.word), default: []]
                .append(AnalysisMatch(entry: entry, form: nil))
            var seen: Set<WordForm> = []
            for form in entry.forms where seen.insert(form).inserted {
                forms[entry.language, default: [:]][lookupKey(form.word), default: []]
                    .append(AnalysisMatch(entry: entry, form: form))
            }
            if entry.speech == "phrase", entry.origin == .attested {
                phrases[entry.language, default: []].append(entry)
            }
        }
        self.forms = forms
        self.phrases = phrases
    }

    func analyze(_ token: String, language: Language) -> [AnalysisMatch] {
        var seen: Set<String> = []
        return (forms[language]?[lookupKey(token)] ?? []).filter {
            let key = "\($0.entry.id)/\($0.form?.grammar ?? "")/\($0.form?.gloss ?? "")"
            return seen.insert(key).inserted
        }.sorted {
            ($0.entry.origin == .attested ? 0 : 1, $0.form == nil ? 0 : 1, $0.entry.word)
                < ($1.entry.origin == .attested ? 0 : 1, $1.form == nil ? 0 : 1, $1.entry.word)
        }
    }

    static func dictionarySearch(language: Language, query: String) async -> [AnalysisMatch] {
        let work = Task.detached(priority: .userInitiated) {
            Lexicon.shared.dictionaryMatches(language: language, query: query)
        }
        return await withTaskCancellationHandler {
            await work.value
        } onCancel: {
            work.cancel()
        }
    }

    func dictionaryMatches(language: Language, query: String) -> [AnalysisMatch] {
        let direct = entries.entries(for: language, matching: query)
        guard !Task.isCancelled else { return [] }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let tokens = words(in: trimmed)
        guard let token = tokens.first, tokens.count == 1, lookupKey(token) == lookupKey(trimmed) else {
            return direct.map { AnalysisMatch(entry: $0, form: nil) }
        }

        let key = lookupKey(trimmed)
        let exact = direct.filter { lookupKey($0.word) == key }
        var seen = Set(exact.map(\.id))
        let documented = analyze(trimmed, language: language).filter {
            $0.form != nil && seen.insert($0.entry.id).inserted
        }
        return exact.map { AnalysisMatch(entry: $0, form: nil) }
            + documented
            + direct.filter { seen.insert($0.id).inserted }.map { AnalysisMatch(entry: $0, form: nil) }
    }

    func relatedPhrases(_ text: String, language: Language) -> [Entry] {
        let ignored: Set<String> = ["a", "an", "the", "of", "to", "is", "at", "in", "and", "it", "this",
                                    "you", "i", "your", "my", "me", "for", "on", "with", "that"]
        let terms = Set(words(in: normalized(text))).subtracting(ignored)
        guard !terms.isEmpty else { return [] }
        let scored = (phrases[language] ?? []).compactMap { entry -> (Entry, Int, Int)? in
            let gloss = Set(words(in: normalized(entry.meaning))).subtracting(ignored)
            let common = gloss.intersection(terms).count
            guard common >= 2 || (common == 1 && terms.count <= 2 && gloss.count <= 4) else { return nil }
            return (entry, common, gloss.symmetricDifference(terms).count)
        }
        return scored.sorted { a, b in
            (-a.1, a.2, a.0.word) < (-b.1, b.2, b.0.word)
        }.prefix(4).map { $0.0 }
    }

    func matchingPhrases(_ text: String, language: Language, english: Bool) -> [Entry] {
        let key = words(in: normalized(text))
        guard !key.isEmpty else { return [] }
        return (phrases[language] ?? []).filter {
            let candidate = english ? $0.meaning : $0.word
            return words(in: normalized(candidate)) == key
        }
    }
}

private func lookupKey(_ word: String) -> String {
    normalized(word.trimmingCharacters(in: CharacterSet(charactersIn: "⁰¹²³⁴⁵⁶⁷⁸⁹")))
        .replacingOccurrences(of: "’", with: "'")
        .trimmingCharacters(in: CharacterSet(charactersIn: "'"))
}

struct Reading {
    let text: String
    let english: String
    let note: String
    let source: URL

    static func sample(for language: Language) -> Reading {
        switch language {
        case .quenya:
            Reading(text: "elen síla", english: "a star shines",
                    note: "Elen means ‘star’. Síla is the verb ‘shines’ in this excerpt from Tolkien’s greeting.",
                    source: URL(string: "https://eldamo.org/content/words/word-2420229959.html")!)
        case .sindarin:
            Reading(text: "a Elbereth Gilthoniel", english: "O Elbereth, Star-kindler",
                    note: "A introduces the address, and Gilthoniel is a title of Elbereth.",
                    source: URL(string: "https://eldamo.org/content/words/word-1965399323.html")!)
        }
    }
}

enum WritingKind: String, CaseIterable, Codable, Identifiable {
    case freeform = "Freeform", letter = "Letter", phrase = "Phrase", poem = "Poem"
    var id: Self { self }
}

struct Draft: Codable, Identifiable {
    var id = UUID()
    var title = ""
    var language: Language = .quenya
    var kind: WritingKind = .freeform
    var english = ""
    var text = ""
    var sourceNotes: [DraftSource]?

    func exportedText(includeSources: Bool) -> String {
        guard includeSources, let sourceNotes, !sourceNotes.isEmpty else { return text }
        return text + "\n\nSource notes from writing assistance\n" + sourceNotes.map {
            "\($0.text) — \($0.note)\n\($0.url.absoluteString)"
        }.joined(separator: "\n\n")
    }

    var displayTitle: String { title.isEmpty ? "Untitled draft" : title }
}

struct DraftSource: Codable, Equatable {
    let text: String
    let note: String
    let url: URL
}

func normalized(_ text: String) -> String {
    text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
}

func words(in text: String) -> [String] {
    text.split { !$0.isLetter && $0 != "'" && $0 != "’" }
        .map(String.init)
        .filter { $0.contains(where: \.isLetter) }
}

extension Array where Element == Entry {
    func entries(for language: Language, matching query: String = "") -> [Entry] {
        let terms = words(in: normalized(query))
        var matches: [Entry] = []
        for entry in self {
            if Task.isCancelled { return [] }
            if entry.language == language && terms.allSatisfy({ term in
                normalized(entry.word + " " + entry.meaning + " " + entry.category).contains(term)
            }) {
                matches.append(entry)
            }
        }
        guard !terms.isEmpty else { return matches }
        let key = terms.joined(separator: " ")
        func rank(_ entry: Entry) -> (Int, Int, String) {
            let exact = lookupKey(entry.word) == key || words(in: normalized(entry.meaning)).joined(separator: " ") == key
            return (exact ? 0 : 1, entry.origin == .attested ? 0 : 1, normalized(entry.word))
        }
        return matches.sorted { rank($0) < rank($1) }
    }
}

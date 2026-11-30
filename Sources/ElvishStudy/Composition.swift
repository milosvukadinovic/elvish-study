import Foundation

struct Composition {
    struct Suggestion: Identifiable {
        let text: String
        let gloss: String
        let note: String
        let entry: Entry
        var grammarSource: URL? = nil
        var id: String { "\(entry.id)/\(text)/\(gloss)" }
    }

    struct WordChoice: Identifiable {
        let id: Int
        let word: String
        let entries: [Entry]
    }

    let input: String
    let suggestions: [Suggestion]
    let choices: [WordChoice]
    var related: [Entry] = []

    static func analyze(_ input: String, language: Language, lexicon: Lexicon = .shared) -> Self {
        let lexiconEntries = lexicon.entries.filter {
            $0.language == language && $0.suitableForSuggestions && $0.origin != .unverified
        }
        let exact = lexicon.matchingPhrases(input, language: language, english: true).map {
            Suggestion(text: $0.word, gloss: $0.meaning,
                       note: "Tolkien-attested phrase · \($0.citations.first ?? "Eldamo")", entry: $0)
        }
        if !exact.isEmpty { return Self(input: input, suggestions: exact, choices: []) }
        let terms = words(in: normalized(input))
        let documented = documentedForms(terms, language: language, entries: lexiconEntries)
        if !documented.isEmpty { return Self(input: input, suggestions: documented, choices: []) }
        let generated = nounPhrase(terms, language: language, entries: lexiconEntries)
        if !generated.isEmpty { return Self(input: input, suggestions: generated, choices: []) }
        let choices = words(in: input).enumerated().map { index, word in
            let matches = lexiconEntries.filter { entry in
                words(in: normalized(entry.meaning)).contains(normalized(word))
            }.sorted { a, b in
                let key = [normalized(word)]
                func rank(_ entry: Entry) -> (Int, Int, Int, String) {
                    let firstSense = entry.meaning.split(whereSeparator: { $0 == ";" || $0 == "," }).first
                    let firstWords = words(in: normalized(String(firstSense ?? "")))
                    let archaic = entry.mark.contains("†") || entry.mark.contains("|")
                    return (entry.origin != .attested ? 1 : 0, firstWords != key ? 1 : 0,
                            archaic ? 1 : 0, entry.word)
                }
                return rank(a) < rank(b)
            }
            return WordChoice(id: index, word: word, entries: Array(matches.prefix(4)))
        }
        return Self(input: input, suggestions: [], choices: choices,
                    related: lexicon.relatedPhrases(input, language: language))
    }

    private static func nounPhrase(_ terms: [String], language: Language, entries: [Entry]) -> [Suggestion] {
        let articleIndex = terms.first.map { ["in", "under", "above", "like"].contains($0) } == true ? 1 : 0
        guard terms.count == articleIndex + 2,
              ["the", "a", "an"].contains(terms[articleIndex]) else { return [] }
        let definite = terms[articleIndex] == "the"
        let noun = terms[articleIndex + 1]
        let gloss = terms.joined(separator: " ")
        let candidates = entries.filter {
            $0.origin == .attested && $0.speech == "n"
                && ($0.meaning.split(whereSeparator: { $0 == ";" || $0 == "," })
                    .contains { words(in: normalized(String($0))) == [noun] }
                    || (language == .quenya && noun == "cave" && $0.word == "rotto"))
        }

        switch language {
        case .quenya:
            let supportedNouns = ["star", "elf", "forest", "hill", "tower", "cave", "roof", "bird",
                                  "friend", "book", "tree", "ship", "king", "queen"]
            guard supportedNouns.contains(noun) else { return [] }
            let prepositions = ["in": "mi", "under": "nu", "above": "or", "like": "ve"]
            let prefix: String
            if articleIndex == 0 {
                prefix = definite ? "i " : ""
            } else if terms[0] == "in", definite {
                prefix = "mí "
            } else {
                guard let preposition = prepositions[terms[0]] else { return [] }
                prefix = preposition + (definite ? " i " : " ")
            }
            return candidates.map {
                Suggestion(text: prefix + $0.word, gloss: gloss,
                           note: "Generated with a Quenya noun-phrase pattern · Eldamo Introductory Quenya §1.2.1–1.2.4",
                           entry: $0,
                           grammarSource: URL(string: "https://eldamo.org/intro-quenya/eldamo-intro-quenya-01.html"))
            }
        case .sindarin:
            guard articleIndex == 0, definite else { return [] }
            return candidates.compactMap { entry in
                guard let form = entry.forms.first(where: {
                    $0.grammar == "soft-mutation" && $0.citation.hasPrefix("PE23/")
                        && !$0.word.contains("ṽ")
                }) else { return nil }
                return Suggestion(text: "e " + form.word, gloss: gloss,
                                  note: "Generated with the late Sindarin article e and a documented mutation · \(form.citation)",
                                  entry: entry,
                                  grammarSource: URL(string: "https://eldamo.org/elvish-essays/late-sindarin-articles-and-mutations.html"))
            }
        }
    }

    private static func inferredGloss(for form: WordForm, of entry: Entry, language: Language) -> String? {
        guard entry.speech == "n",
              let singular = entry.meaning.split(whereSeparator: { $0 == ";" || $0 == "," }).first else { return nil }
        let plurals = ["star": "stars", "elf": "elves", "friend": "friends", "tree": "trees",
                       "forest": "forests", "bird": "birds", "king": "kings", "sign": "signs",
                       "book": "books", "ship": "ships", "hill": "hills"]
        let headword = normalized(String(singular))
        guard let plural = plurals[headword] else { return nil }
        switch form.grammar {
        case "plural": return plural
        case "genitive plural" where language == .quenya: return "of " + plural
        case "genitive" where language == .quenya: return "of a " + headword
        default: return nil
        }
    }

    private static func documentedForms(_ terms: [String], language: Language, entries: [Entry]) -> [Suggestion] {
        guard !terms.isEmpty, terms.count <= 6 else { return [] }
        var seen: Set<String> = []
        var matches: [Suggestion] = []
        for entry in entries where entry.origin == .attested {
            for form in entry.forms {
                let gloss = form.gloss.isEmpty ? inferredGloss(for: form, of: entry, language: language) : form.gloss
                guard let gloss, !gloss.isEmpty, terms == words(in: normalized(gloss)) else { continue }
                let suggestion = Suggestion(text: form.word, gloss: gloss,
                                            note: "Documented \(form.grammar) of \(entry.word) · \(form.citation)"
                                                + (form.gloss.isEmpty ? " · Inferred English gloss" : ""),
                                            entry: entry)
                if seen.insert(suggestion.id).inserted { matches.append(suggestion) }
            }
        }
        return matches
    }
}

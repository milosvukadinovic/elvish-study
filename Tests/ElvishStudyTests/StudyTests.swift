import Foundation
import Testing
@testable import ElvishStudy

@Test func bundledLexiconPreservesProvenanceAndSearch() throws {
    let lexicon = Lexicon.shared
    #expect(lexicon.version == "0.8.14")
    #expect(lexicon.entries.count == 14_397)
    #expect(Set(lexicon.entries.map(\.id)).count == lexicon.entries.count)

    let love = try #require(lexicon.entries.entries(for: .quenya, matching: "melme").first)
    #expect(love.word == "melmë")
    #expect(love.origin == .attested)
    #expect(love.citations.contains { $0.hasPrefix("NM/") })

    let astronomy = try #require(lexicon.entries.first { $0.id == "4154028403" })
    #expect(astronomy.origin == .coinage)
    #expect(astronomy.citations.contains { $0.contains("NQ-Wiki") })
    #expect(lexicon.entries.contains { $0.historical })
    #expect(lexicon.entries.contains { $0.origin == .reconstruction })
}

@Test func readingResolvesDocumentedFormsByLanguage() {
    let lexicon = Lexicon.shared
    #expect(lexicon.analyze("ELENI", language: .quenya).contains {
        $0.entry.word == "elen" && $0.form?.grammar == "plural"
    })
    #expect(lexicon.analyze("mellyn", language: .sindarin).contains {
        $0.entry.word == "mellon" && $0.form?.grammar == "plural"
    })
    #expect(lexicon.analyze("mellyn", language: .quenya).isEmpty)
    #expect(lexicon.analyze("zzzxzzzx", language: .sindarin).isEmpty)
}

@Test func compositionDistinguishesSourcesPatternsAndUnsupportedLines() {
    let attested = Composition.analyze("A star shines on the hour of our meeting!", language: .quenya)
    #expect(attested.suggestions.contains { $0.entry.id == "2420229959" && $0.grammarSource == nil })

    let quenya = Composition.analyze("in the cave", language: .quenya)
    #expect(quenya.suggestions.contains { $0.text == "mí rotto" && $0.grammarSource != nil })

    let sindarin = Composition.analyze("the friend", language: .sindarin)
    #expect(sindarin.suggestions.contains { $0.text == "e vellon" && $0.grammarSource != nil })

    let plural = Composition.analyze("friends", language: .sindarin)
    #expect(plural.suggestions.contains { $0.text == "mellyn" })

    let unsupported = Composition.analyze("a star crashes into a calculator", language: .sindarin)
    #expect(unsupported.suggestions.isEmpty)
    #expect(unsupported.choices.count == 6)
    #expect(unsupported.choices.first(where: { $0.word == "star" })?.entries.contains {
        $0.word == "gil"
    } == true)
}

@Test func reviewsAndDraftsPersistThroughTheirStorageFormat() throws {
    let now = Date(timeIntervalSince1970: 1_700_000_000)
    let calendar = Calendar(identifier: .iso8601)
    var review = ReviewRecord()
    review.grade(recalled: true, at: now, calendar: calendar)
    #expect(review.due == calendar.date(byAdding: .day, value: 1, to: now))
    review.grade(recalled: false, at: now, calendar: calendar)
    let persisted = try JSONDecoder().decode(ReviewRecord.self, from: JSONEncoder().encode(review))
    #expect(persisted.successes == 0)
    #expect(persisted.due == now.addingTimeInterval(60))

    let old = Data("""
        {"id":"6EA11BA8-AA31-4208-B9C6-3F3093A6469F","title":"Greeting","language":"Sindarin","kind":"Letter","english":"friend","text":"mellon"}
        """.utf8)
    var draft = try JSONDecoder().decode(Draft.self, from: old)
    #expect(draft.kind == .letter)
    #expect(draft.sourceNotes == nil)
    draft.sourceNotes = [DraftSource(text: "mellon", note: "PE17/41",
                                     url: try #require(URL(string: "https://eldamo.org/")))]
    #expect(draft.exportedText(includeSources: false) == "mellon")
    #expect(draft.exportedText(includeSources: true).contains("PE17/41"))
}

@Test func backgroundLookupKeepsLanguageAndRanking() async {
    let quenya = await Entry.search(language: .quenya, query: "melme")
    #expect(quenya.first?.word == "melmë")
    #expect(quenya.allSatisfy { $0.language == .quenya })

    let sindarin = await Entry.search(language: .sindarin, query: "mellon")
    #expect(sindarin.first?.word == "mellon")
    #expect(sindarin.allSatisfy { $0.language == .sindarin })
}

@Test func pronunciationHandlesStressLengthAndLanguageSpecificSounds() {
    #expect(WordPronunciation.make("Namárië", language: .quenya)?.syllables == "na·MÁ·ri·ë")
    #expect(WordPronunciation.make("Namárië", language: .quenya)?.ipa == "naˈmaː.ri.ɛ")
    #expect(WordPronunciation.make("lómë", language: .quenya)?.ipa == "ˈlɔː.mɛ")
    #expect(WordPronunciation.make("quessë", language: .quenya)?.ipa == "ˈkwɛs.sɛ")
    #expect(WordPronunciation.make("galadh", language: .sindarin)?.ipa == "ˈɡɑ.lɑð")
    #expect(WordPronunciation.make("iant", language: .sindarin)?.ipa == "jɑnt")
    #expect(WordPronunciation.make("mellyn", language: .sindarin)?.ipa == "ˈmɛl.lyn")
    #expect(WordPronunciation.make("dû", language: .sindarin)?.ipa == "duːː")
    #expect(WordPronunciation.make("raxa", language: .quenya)?.ipa == "ˈra.ksa")
    #expect(WordPronunciation.make("di’ñuruthos", language: .sindarin) == nil)
    #expect(WordPronunciation.make("nd-", language: .quenya) == nil)
    #expect(WordPronunciation.make("Lefnui", language: .sindarin) == nil)
}

@Test func pronunciationCoverageUsesOnlyEligibleEntries() {
    let entries = Lexicon.shared.entries
    for language in Language.allCases {
        let modern = entries.filter { $0.language == language && !$0.historical }
        let readable = modern.filter { WordPronunciation.forEntry($0) != nil }
        #expect(readable.count > modern.count / 2)
        print("\(language.rawValue): \(readable.count)/\(modern.count) modern entries with previews")
    }
    #expect(entries.filter(\.historical).allSatisfy { WordPronunciation.forEntry($0) == nil })
}

@Test func practiceVoiceKeepsIPAAndOffersSlowerPlayback() {
    let profile = PracticeVoice.elvishInspired
    #expect(profile.preferredLocales(for: .quenya) == ["it-IT", "en-GB"])
    #expect(profile.preferredLocales(for: .sindarin) == ["cy-GB", "en-GB"])
    let normal = profile.utterance(word: "galadh", ipa: "ˈɡɑ.lɑð", language: .sindarin, voice: nil, slowly: false)
    let slow = profile.utterance(word: "galadh", ipa: "ˈɡɑ.lɑð", language: .sindarin, voice: nil, slowly: true)
    #expect(slow.rate < normal.rate)
    #expect(normal.attributedSpeechString.string == "galadh")
    #expect(normal.attributedSpeechString.attributes(at: 0, effectiveRange: nil).values.contains {
        $0 as? String == "ˈɡɑ.lɑð"
    })
}

@Test func portableVoicePackMatchesDictionaryAndContainsPlayableAudio() throws {
    let pack = try #require(VoicePack.audition)
    #expect(pack.voiceID == "elven-audition-v1")
    #expect(pack.clips.count == 11)
    #expect(Set(pack.clips.map(\.language)) == Set(Language.allCases))
    #expect(Set(pack.clips.map(\.id)).count == pack.clips.count)

    for clip in pack.clips {
        let entry = try #require(Lexicon.shared.entries.first { $0.id == clip.entryID })
        let pronunciation = try #require(WordPronunciation.forEntry(entry))
        #expect(pack.clip(for: entry, pronunciation: pronunciation)?.file == clip.file)
        let player = try VoicePack.player(for: clip, slowly: true)
        #expect(player.duration > 0.1)
        #expect(player.numberOfChannels == 1)
        #expect(player.rate == 0.75)
    }
}

@Test func dictionaryLookupReturnsDocumentedLemmasWithoutDuplicatingEntries() async throws {
    let sindarin = await Lexicon.dictionarySearch(language: .sindarin, query: "MELLYN")
    let friend = try #require(sindarin.first { $0.entry.id == "2964964287" })
    #expect(friend.entry.word == "mellon")
    #expect(friend.form?.grammar == "plural")
    #expect(friend.form?.citation.hasPrefix("PE17/") == true)
    #expect(Set(sindarin.map { $0.entry.id }).count == sindarin.count)
    #expect(!Lexicon.shared.dictionaryMatches(language: .quenya, query: "mellyn").contains { $0.entry.id == friend.entry.id })
    #expect(Lexicon.shared.dictionaryMatches(language: .quenya, query: "eleni")
        .contains { $0.entry.word == "elen" && $0.form?.grammar == "plural" })
    let headword = Lexicon.shared.dictionaryMatches(language: .sindarin, query: "mellon").first
    #expect(headword?.entry.word == "mellon")
    #expect(headword?.form == nil)
}

@Test @MainActor func bundledMacIconHasRetinaDimensions() throws {
    let icon = try #require(AppBrand.image)
    #expect(icon.representations.contains { $0.pixelsWide == 1024 && $0.pixelsHigh == 1024 })
}

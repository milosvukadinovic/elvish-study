import SwiftUI

struct Lesson: Identifiable {
    let id: String
    let title: String
    let explanation: String
    let question: String
    let options: [String]
    let answer: String
    let feedback: String
    let source: URL

    init(_ id: String, _ title: String, _ explanation: String, _ question: String,
         _ options: [String], _ answer: String, _ feedback: String, _ source: String) {
        self.id = id
        self.title = title
        self.explanation = explanation
        self.question = question
        self.options = options
        self.answer = answer
        self.feedback = feedback
        self.source = URL(string: "https://eldamo.org/" + source)!
    }

    static func course(for language: Language) -> [Lesson] {
        switch language {
        case .quenya: [
            Lesson("q-vowels", "Vowels and spelling",
                   "An acute accent marks a long vowel. The dots in ë remind the reader to pronounce the vowel. Quenya c has a k sound.",
                   "Which spelling marks a long vowel?", ["ë", "é", "e"], "é",
                   "The acute accent in é marks length.",
                   "intro-quenya/eldamo-intro-quenya-01.html"),
            Lesson("q-plural", "Noun plurals",
                   "Quenya nouns have several plural patterns. Elen adds -i, while elda adds -r. Check a noun’s documented forms when you first use it.",
                   "Which is the usual plural of elen, ‘star’?", ["eldar", "elenion", "eleni"], "eleni",
                   "Eleni is the usual plural. Elenion is a genitive plural and can mean ‘of stars’.",
                   "content/words/word-1319998893.html"),
            Lesson("q-article", "Articles and noun phrases",
                   "Quenya uses i for the definite article in phrases such as i atan, ‘the man’. An indefinite noun can stand alone, as in elda, ‘an elf’.",
                   "Which means ‘the forest’?", ["taurë", "i taurë", "mí taurë"], "i taurë",
                   "Here i marks a particular forest. Mí taurë would mean ‘in the forest’.",
                   "intro-quenya/eldamo-intro-quenya-01.html"),
            Lesson("q-case", "Case and relationships",
                   "A noun’s ending can express a relationship. The genitive plural elenion comes from eleni, ‘stars’.",
                   "What can elenion mean?", ["towards a star", "a star", "of stars"], "of stars",
                   "The plural eleni combines with -on to express ‘of stars’.",
                   "content/words/word-1319998893.html"),
            Lesson("q-reading", "Read a short phrase",
                   "In elen síla, elen is the subject and síla expresses what the star is doing. Read the phrase as a unit.",
                   "How would you gloss elen síla?", ["of the stars", "a star shines", "the star-kindler"],
                   "a star shines", "Elen is ‘star’ and síla is ‘shines’.",
                   "content/words/word-2420229959.html")
        ]
        case .sindarin: [
            Lesson("s-digraphs", "Read consonant pairs",
                   "The letters th, dh, ch, and ph can each represent one consonant. Recognizing them helps when comparing related forms.",
                   "Which letters represent a single consonant at the end of rath?", ["at", "ra", "th"], "th",
                   "Read rath as ending in the single consonant written th.",
                   "content/words/word-2894407865.html"),
            Lesson("s-plural", "Noun plurals",
                   "Sindarin often changes a vowel inside a noun to mark the plural. The documented plural of mellon has a different second vowel.",
                   "Which is a documented plural of mellon?", ["melloni", "mellyn", "mellonir"], "mellyn",
                   "Mellyn is documented as the plural in PE17/97.",
                   "content/words/word-2964964287.html"),
            Lesson("s-mutation", "Recognize soft mutation",
                   "In some grammatical settings the initial consonant of a Sindarin word changes. Tolkien’s late notes record mellon and its mutated form vellon.",
                   "Which headword should you look up for vellon?", ["mellon", "mellyn", "gil"], "mellon",
                   "Vellon is a mutated form of mellon, ‘friend’. Mellyn is a plural.",
                   "content/words/word-2964964287.html"),
            Lesson("s-article", "Compare the articles",
                   "Sindarin sources show different article systems. In one late account, the singular article e can be followed by soft mutation, as in e vellon.",
                   "Which late construction means ‘the friend’?", ["a Elbereth", "e vellon", "mellyn"],
                   "e vellon", "E is the late article in this example, and vellon is the mutated noun.",
                   "elvish-essays/late-sindarin-articles-and-mutations.html"),
            Lesson("s-reading", "Read an invocation",
                   "In a Elbereth Gilthoniel, a marks direct address. Gilthoniel is a title associated with kindling stars.",
                   "What is the role of a in this phrase?", ["direct address", "plural ending", "past tense"],
                   "direct address", "Here a works like ‘O’ in English.",
                   "content/words/word-1965399323.html")
        ]
        }
    }
}

struct ReviewRecord: Codable {
    var successes = 0
    var due = Date.distantPast

    mutating func grade(recalled: Bool, at date: Date = .now, calendar: Calendar = .current) {
        if recalled {
            successes = min(successes + 1, 6)
            let interval = [1, 3, 7, 14, 30, 60][successes - 1]
            due = calendar.date(byAdding: .day, value: interval, to: date) ?? date
        } else {
            successes = 0
            due = date.addingTimeInterval(60)
        }
    }
}

struct LearnView: View {
    let language: Language
    let saved: Set<String>

    @AppStorage("study.completedLessons") private var completed = ""
    @State private var mode = Mode.lessons
    @State private var selectedLesson: String?
    @State private var selectedAnswer: String?

    private enum Mode: String, CaseIterable {
        case lessons = "Lessons", pronunciation = "Pronunciation", cards = "Flashcards", prompts = "Writing prompts"
    }

    private var lessons: [Lesson] { Lesson.course(for: language) }
    private var completedIDs: Set<String> { Set(completed.split(separator: "|").map(String.init)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Picker("Study activity", selection: $mode) {
                ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            switch mode {
            case .lessons: lessonView
            case .pronunciation: PronunciationView(language: language)
            case .cards: FlashcardView(language: language, saved: saved)
            case .prompts: promptsView
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        .navigationTitle("Learn")
    }

    private var lessonView: some View {
        let lesson = lessons.first { $0.id == selectedLesson } ?? lessons[0]
        return VStack(alignment: .leading, spacing: 16) {
            Picker("Lesson", selection: Binding(get: { lesson.id }, set: { selectedLesson = $0 })) {
                ForEach(lessons) {
                    Text(completedIDs.contains($0.id) ? "\($0.title) ✓" : $0.title).tag($0.id)
                }
            }
            Text("\(lessons.filter { completedIDs.contains($0.id) }.count) of \(lessons.count) completed")
                .font(.caption).foregroundStyle(.secondary)
            Text(lesson.title).font(.title2)
            Text(lesson.explanation)
            Text(lesson.question).font(.headline)
            ForEach(lesson.options, id: \.self) { option in
                Button(option) {
                    selectedAnswer = option
                    if option == lesson.answer {
                        completed = completedIDs.union([lesson.id]).sorted().joined(separator: "|")
                    }
                }
            }
            if let selectedAnswer {
                Text(selectedAnswer == lesson.answer ? lesson.feedback : "Try another answer.")
                    .foregroundStyle(.secondary)
            }
            Link("Read the source and examples", destination: lesson.source)
        }
        .onChange(of: lesson.id) { selectedAnswer = nil }
    }

    private var promptsView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Try a short draft").font(.title2)
            Text("Write a greeting for a friend. Look for a documented phrase before creating your own.")
            Text("Describe the night sky in one line. Find two possible words for your image and compare their sources.")
            Text("Draft a brief note for someone you miss. Underline the idea you most want to preserve as you simplify the English.")
            Text("Open Write to save your work and compare vocabulary.").foregroundStyle(.secondary)
        }
    }
}

private struct FlashcardView: View {
    let language: Language
    let saved: Set<String>

    @AppStorage("study.reviews") private var storedReviews = Data()
    @State private var onlySaved = false
    @State private var reverse = false
    @State private var revealed = false
    @State private var now = Date.now

    private var reviews: [String: ReviewRecord] {
        get { (try? JSONDecoder().decode([String: ReviewRecord].self, from: storedReviews)) ?? [:] }
        nonmutating set {
            if let data = try? JSONEncoder().encode(newValue) { storedReviews = data }
        }
    }

    private var deck: [Entry] {
        if onlySaved { return Entry.all.filter { $0.language == language && saved.contains($0.id) } }
        let starter = language == .quenya
            ? ["1319998893", "1450662337", "3184160293", "4154028403"]
            : ["60902367", "2964964287", "2641515313"]
        let ids = Set(starter)
        return Entry.all.filter { $0.language == language && ids.contains($0.id) }
    }

    private func key(_ entry: Entry) -> String { entry.id + (reverse ? "/english" : "/elvish") }

    var body: some View {
        let records = reviews
        let due = deck.filter { (records[key($0)]?.due ?? .distantPast) <= now }.sorted {
            let first = records[key($0)]?.due ?? .distantPast
            let second = records[key($1)]?.due ?? .distantPast
            return first == second ? $0.word < $1.word : first < second
        }
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("\(due.count) due").font(.title2)
                Spacer()
                Toggle("Saved words only", isOn: $onlySaved)
                Toggle("English first", isOn: $reverse)
            }
            if let card = due.first {
                GroupBox {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(reverse ? card.meaning : card.word).font(.largeTitle)
                        if revealed {
                            EntryView(entry: card)
                            HStack {
                                Button("Again") { grade(card, recalled: false) }
                                Button("Remembered") { grade(card, recalled: true) }
                            }
                        } else {
                            Button("Reveal answer") { revealed = true }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                }
            } else if deck.isEmpty {
                ContentUnavailableView("No saved cards", systemImage: "bookmark",
                                       description: Text("Bookmark words in the dictionary to practice them here."))
            } else {
                ContentUnavailableView("You’re caught up", systemImage: "checkmark.circle",
                                       description: Text("Cards return when their next review is due."))
                Button("Check for due cards") { now = .now }
            }
        }
        .onChange(of: onlySaved) { reset() }
        .onChange(of: reverse) { reset() }
    }

    private func reset() {
        revealed = false
        now = .now
    }

    private func grade(_ entry: Entry, recalled: Bool) {
        var updated = reviews
        let id = key(entry)
        updated[id, default: ReviewRecord()].grade(recalled: recalled)
        reviews = updated
        reset()
    }
}

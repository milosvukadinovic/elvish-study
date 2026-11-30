import SwiftUI
import UniformTypeIdentifiers

struct WritingView: View {
    let defaultLanguage: Language
    let saved: Set<String>

    @AppStorage("study.drafts") private var storedDrafts = Data()
    @State private var selection: UUID?
    @State private var exporting = false
    @State private var exportFile = TextExport(text: "")
    @State private var exportName = "Elvish draft"
    @State private var exportError: String?

    private var drafts: [Draft] {
        get { (try? JSONDecoder().decode([Draft].self, from: storedDrafts)) ?? [] }
        nonmutating set {
            if let data = try? JSONEncoder().encode(newValue) { storedDrafts = data }
        }
    }

    var body: some View {
        HSplitView {
            VStack(alignment: .leading) {
                Button("New draft", systemImage: "plus") {
                    let draft = Draft(language: defaultLanguage)
                    drafts = drafts + [draft]
                    selection = draft.id
                }
                List(drafts, selection: $selection) { draft in
                    VStack(alignment: .leading) {
                        Text(draft.displayTitle)
                        Text("\(draft.language.rawValue) · \(draft.kind.rawValue)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .tag(draft.id)
                }
                .listStyle(.plain)
            }
            .padding(12)
            .frame(minWidth: 170, idealWidth: 195)
            if let draft = drafts.first(where: { $0.id == selection }) {
                DraftEditor(draft: Binding(get: {
                    drafts.first(where: { $0.id == draft.id }) ?? draft
                }, set: { updated in
                    drafts = drafts.map { $0.id == updated.id ? updated : $0 }
                }), saved: saved, export: { includeSources in
                    exportFile = TextExport(text: draft.exportedText(includeSources: includeSources))
                    exportName = draft.displayTitle
                    exporting = true
                })
                .id(draft.id)
                .frame(minWidth: 430)
            } else {
                ContentUnavailableView("Choose or create a draft", systemImage: "square.and.pencil")
                    .frame(minWidth: 430)
            }
        }
        .onAppear { if selection == nil { selection = drafts.first?.id } }
        .navigationTitle("Write")
        .fileExporter(isPresented: $exporting, document: exportFile, contentType: .plainText,
                      defaultFilename: exportName) { result in
            if case .failure(let error) = result { exportError = error.localizedDescription }
        }
        .alert("Couldn’t export draft", isPresented: Binding(get: { exportError != nil },
                                                               set: { if !$0 { exportError = nil } })) {
            Button("OK") { exportError = nil }
        } message: {
            Text(exportError ?? "")
        }
    }
}

private struct DraftEditor: View {
    @Binding var draft: Draft
    let saved: Set<String>
    let export: (Bool) -> Void

    @State private var query = ""
    @State private var submittedQuery: String?
    @State private var completedLookup: Lookup?
    @State private var vocabularyMatches: [Entry] = []

    private struct Lookup: Equatable {
        let language: Language
        let query: String
    }

    private var lookup: Lookup? {
        submittedQuery.map { Lookup(language: draft.language, query: $0) }
    }
    @State private var showPhrase = false
    @State private var composition: Composition?
    @State private var mode = WritingMode.guided

    private enum WritingMode: String, CaseIterable {
        case guided = "Guided"
        case draft = "Draft suggestions"
    }

    private var sample: Reading { .sample(for: draft.language) }
    private var matchesExample: Bool {
        words(in: normalized(draft.english)) == words(in: normalized(sample.english))
    }

    private var suggestions: [Entry] {
        if lookup == nil {
            return Array(Entry.all.filter { $0.language == draft.language && saved.contains($0.id) }.prefix(12))
        }
        return vocabularyMatches
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Draft title", text: $draft.title).textFieldStyle(.roundedBorder)
            HStack {
                Picker("Language", selection: $draft.language) {
                    ForEach(Language.allCases) { Text($0.rawValue).tag($0) }
                }
                Picker("Format", selection: $draft.kind) {
                    ForEach(WritingKind.allCases) { Text($0.rawValue).tag($0) }
                }
                Spacer()
                Menu("Export") {
                    Button("Plain text") { export(false) }
                    Button("Text with source notes") { export(true) }
                        .disabled(draft.sourceNotes?.isEmpty != false)
                }
                .disabled(draft.text.isEmpty)
            }
            TextField("English notes or intended meaning", text: $draft.english, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(2...4)
                .onChange(of: matchesExample) { if matchesExample { showPhrase = true } }
            HStack {
                Text("Elvish draft").font(.headline)
                Spacer()
                Picker("Writing mode", selection: $mode) {
                    ForEach(WritingMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            TextEditor(text: $draft.text)
                .accessibilityLabel("Elvish draft")
                .font(.title3)
                .frame(minHeight: 100)
                .border(.quaternary)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if mode == .draft {
                        Button("Analyze English line") {
                            composition = Composition.analyze(draft.english, language: draft.language)
                        }
                        .disabled(words(in: draft.english).isEmpty)
                        if let composition {
                            compositionResults(composition)
                        }
                    } else {
                        vocabularySuggestions
                    }
                    examplePhrase
                }
            }
            .frame(minHeight: 110, maxHeight: 230)
        }
        .padding(20)
        .task(id: lookup) { [lookup] in
            guard let lookup else {
                completedLookup = nil
                vocabularyMatches = []
                return
            }
            let matches = await Entry.search(language: lookup.language, query: lookup.query)
            guard !Task.isCancelled else { return }
            vocabularyMatches = Array(matches.lazy.filter(\.suitableForSuggestions).prefix(12))
            completedLookup = lookup
        }
        .onChange(of: draft.english) { composition = nil }
        .onChange(of: draft.language) { composition = nil }
    }

    private var vocabularySuggestions: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("Find vocabulary for your draft", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(submitLookup)
                Button("Search", action: submitLookup)
            }
            if lookup != completedLookup, lookup != nil {
                ProgressView("Searching vocabulary…").controlSize(.small)
            } else {
                if lookup == nil, !suggestions.isEmpty {
                    Text("Bookmarked words").font(.headline)
                } else if lookup != nil, suggestions.isEmpty {
                    Text("No matching words in the dictionary.").foregroundStyle(.secondary)
                }
                ForEach(suggestions) { entry in
                    HStack {
                        EntryView(entry: entry)
                        Spacer()
                        Button("Insert") { insert(entry) }
                    }
                }
            }
        }
    }

    private func submitLookup() {
        submittedQuery = words(in: query).isEmpty ? nil : query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var examplePhrase: some View {
        DisclosureGroup(matchesExample ? "Matching attested phrase" : "Attested example phrase",
                        isExpanded: $showPhrase) {
            HStack {
                VStack(alignment: .leading) {
                    Text(sample.text).font(.headline)
                    Text(sample.english)
                    Text(sample.note).foregroundStyle(.secondary)
                    Link("Source and commentary", destination: sample.source)
                }
                Spacer()
                Button("Insert") {
                    let note = DraftSource(text: sample.text, note: sample.english, url: sample.source)
                    insert(sample.text, notes: [note])
                }
            }
            .padding(.top, 6)
        }
    }

    @ViewBuilder
    private func compositionResults(_ result: Composition) -> some View {
        if result.suggestions.isEmpty {
            Text("No documented rendering matches this line. Explore these word choices or try a shorter phrase.")
                .foregroundStyle(.secondary)
            if !result.related.isEmpty {
                DisclosureGroup("Related attested phrases") {
                    Text("Compare the English meaning before using one of these phrases.")
                        .font(.caption).foregroundStyle(.secondary)
                    ForEach(result.related) { entry in
                        HStack {
                            EntryView(entry: entry)
                            Spacer()
                            Button("Insert phrase") { insert(entry) }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            ForEach(result.choices) { choice in
                DisclosureGroup("\(choice.word) · \(choice.entries.count) word choices") {
                    ForEach(choice.entries) { entry in
                        HStack {
                            EntryView(entry: entry)
                            Spacer()
                            Button("Insert word") { insert(entry) }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        } else {
            ForEach(result.suggestions) { suggestion in
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(suggestion.text).font(.headline)
                        Text(suggestion.gloss)
                        Link(suggestion.note, destination: suggestion.grammarSource ?? suggestion.entry.source)
                            .font(.caption)
                        if suggestion.grammarSource != nil {
                            Link("Noun source", destination: suggestion.entry.source).font(.caption)
                        }
                    }
                    Spacer()
                    Button("Insert") {
                        var notes: [DraftSource] = [
                            .init(text: suggestion.text, note: suggestion.note,
                                  url: suggestion.grammarSource ?? suggestion.entry.source)
                        ]
                        if suggestion.grammarSource != nil {
                            notes.append(source(for: suggestion.entry))
                        }
                        insert(suggestion.text, notes: notes)
                    }
                }
            }
        }
    }

    private func source(for entry: Entry) -> DraftSource {
        DraftSource(text: entry.word,
                    note: ([entry.origin.rawValue] + entry.citations.prefix(2)).joined(separator: " · "),
                    url: entry.source)
    }

    private func insert(_ entry: Entry) {
        insert(entry.word, notes: [source(for: entry)])
    }

    private func insert(_ text: String, notes: [DraftSource]) {
        var updated = draft
        if let last = updated.text.last, !last.isWhitespace { updated.text.append(" ") }
        updated.text.append(text)
        var sources = updated.sourceNotes ?? []
        for note in notes where !sources.contains(note) { sources.append(note) }
        updated.sourceNotes = sources
        draft = updated
    }
}

private struct TextExport: FileDocument {
    static let readableContentTypes: [UTType] = [.plainText]
    let text: String

    init(text: String) { self.text = text }

    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents,
              let text = String(data: contents, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.text = text
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

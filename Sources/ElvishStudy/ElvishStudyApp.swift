import AppKit
import SwiftUI

@main
struct ElvishStudyApp: App {
    @NSApplicationDelegateAdaptor(StudyAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup("Elvish Study") {
            StudyView()
                .frame(minWidth: 850, minHeight: 560)
        }
    }
}

@MainActor
private final class StudyAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        if let icon = AppBrand.image {
            NSApp.applicationIconImage = icon
        }
    }
}

@MainActor
enum AppBrand {
    static let iconURL: URL? = {
        let relative = "Brand/mac-icon.png"
        let installed = Bundle.main.resourceURL?
            .appendingPathComponent("ElvishStudy_ElvishStudy.bundle")
            .appendingPathComponent(relative)
        if let installed, FileManager.default.fileExists(atPath: installed.path) { return installed }
        return Bundle.module.resourceURL?.appendingPathComponent(relative)
    }()

    static let image = iconURL.flatMap { NSImage(contentsOf: $0) }
}

private enum Section: String, CaseIterable, Identifiable {
    case dictionary = "Dictionary", learn = "Learn", read = "Read", write = "Write"
    var id: Self { self }

    var icon: String {
        switch self {
        case .dictionary: "book"
        case .learn: "rectangle.on.rectangle"
        case .read: "text.alignleft"
        case .write: "square.and.pencil"
        }
    }
}

private struct StudyView: View {
    @AppStorage("study.language") private var language = Language.quenya
    @AppStorage("study.savedWords") private var savedWords = ""
    @State private var selection: Section? = .dictionary
    @State private var learnActivity = LearnActivity.lessons
    @State private var selectedMatch: AnalysisMatch?
    @State private var pronunciationLanguage: Language?

    private var saved: Set<String> { Set(savedWords.split(separator: "|").map(String.init)) }

    var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    if let image = AppBrand.image {
                        Image(nsImage: image).resizable().scaledToFit().frame(width: 36, height: 36)
                            .accessibilityHidden(true)
                    }
                    Text("Elvish Study").font(.system(.headline, design: .serif))
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)

                List(Section.allCases, selection: $selection) { section in
                    Label(section.rawValue, systemImage: section.icon).tag(section)
                }
            }
            .navigationSplitViewColumnWidth(ideal: 180)
        } detail: {
            switch selection ?? .dictionary {
            case .dictionary:
                DictionaryView(language: language, saved: saved, toggleSaved: toggleSaved) { selectedMatch = $0 }
            case .learn: LearnView(language: language, saved: saved, mode: $learnActivity).id(language)
            case .read:
                ReaderView(language: language) { selectedMatch = $0 }.id(language)
            case .write: WritingView(defaultLanguage: language, saved: saved)
            }
        }
        .onAppear {
            let oldIDs = saved.filter { $0.contains("/") }
            if !oldIDs.isEmpty, !Entry.all.isEmpty {
                var migrated = saved.subtracting(oldIDs)
                for oldID in oldIDs {
                    if let entry = Entry.all.first(where: { $0.legacyID == oldID && !$0.historical }) {
                        migrated.insert(entry.id)
                    }
                }
                savedWords = migrated.sorted().joined(separator: "|")
            }
        }
        .sheet(item: $selectedMatch, onDismiss: openPronunciationIfRequested) { match in
            EntryDetail(entry: match.entry, form: match.form, saved: saved.contains(match.entry.id),
                        toggleSaved: { toggleSaved(match.entry) }) {
                pronunciationLanguage = match.entry.language
                selectedMatch = nil
            }
        }
        .toolbar {
            if selection != .write {
                Picker("Study language", selection: $language) {
                    ForEach(Language.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private func openPronunciationIfRequested() {
        guard let pronunciationLanguage else { return }
        self.pronunciationLanguage = nil
        language = pronunciationLanguage
        learnActivity = .pronunciation
        selection = .learn
    }

    private func toggleSaved(_ entry: Entry) {
        var updated = saved
        if updated.remove(entry.id) == nil { updated.insert(entry.id) }
        savedWords = updated.sorted().joined(separator: "|")
    }
}

private struct DictionaryView: View {
    let language: Language
    let saved: Set<String>
    let toggleSaved: (Entry) -> Void
    let openEntry: (AnalysisMatch) -> Void

    @State private var query = ""
    @State private var submitted = Submission(query: "")
    @State private var completedRequest: Request?
    @State private var matches: [AnalysisMatch] = []

    private struct Submission: Equatable {
        let query: String
        let id = UUID()
    }

    private struct Request: Equatable {
        let language: Language
        let submission: Submission
    }

    private static let themes = Set(Entry.all.map(\.theme)).sorted()

    private var request: Request { Request(language: language, submission: submitted) }
    private var isSearching: Bool { completedRequest != request }

    @State private var theme = "All themes"
    @State private var origin: Origin?
    @State private var onlySaved = false
    @State private var showHistorical = false
    @State private var resultLimit = 100
    private var results: [AnalysisMatch] {
        matches.filter { match in
            let entry = match.entry
            return (theme == "All themes" || entry.theme == theme)
                && (origin == nil || entry.origin == origin)
                && (!onlySaved || saved.contains(entry.id))
                && (showHistorical || onlySaved || !entry.historical)
        }
    }

    var body: some View {
        let results = results
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                TextField("Find an Elvish word or English meaning", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Dictionary search")
                    .onSubmit(submitSearch)
                Button("Search", systemImage: "magnifyingglass", action: submitSearch)
            }
            HStack {
                Picker("Theme", selection: $theme) {
                    ForEach(["All themes"] + (completedRequest == nil ? [] : Self.themes), id: \.self) {
                        Text($0).tag($0)
                    }
                }
                Picker("Origin", selection: $origin) {
                    Text("All origins").tag(nil as Origin?)
                    ForEach(Origin.allCases, id: \.self) { Text($0.rawValue).tag(Optional($0)) }
                }
                Toggle("Saved only", isOn: $onlySaved)
            }
            HStack {
                Toggle("Include historical forms", isOn: $showHistorical)
                Spacer()
                if !isSearching {
                    Text("\(results.count.formatted()) entries").foregroundStyle(.secondary)
                }
                if !isSearching, !Lexicon.shared.version.isEmpty {
                    Link("Eldamo by Paul Strack · CC BY 4.0",
                         destination: URL(string: "https://eldamo.org/")!)
                        .font(.caption)
                }
            }
            if isSearching {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("Searching dictionary…").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if Lexicon.shared.version.isEmpty {
                ContentUnavailableView("Lexicon unavailable", systemImage: "exclamationmark.triangle")
            } else if results.isEmpty {
                ContentUnavailableView("No matching words", systemImage: "magnifyingglass")
            } else {
                List {
                    ForEach(results.prefix(resultLimit)) { match in
                        let entry = match.entry
                        HStack(alignment: .top) {
                            Button { openEntry(match) } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(entry.word).font(.title3)
                                    Text(entry.meaning)
                                    if let form = match.form {
                                        Text("\(form.word) · \(form.grammar)").font(.caption)
                                    }
                                    Text("\(entry.period) · \(entry.origin.rawValue)")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Spacer()
                            Button {
                                toggleSaved(entry)
                            } label: {
                                Image(systemName: saved.contains(entry.id) ? "bookmark.fill" : "bookmark")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(saved.contains(entry.id) ? "Remove bookmark" : "Bookmark word")
                        }
                        .padding(.vertical, 5)
                    }
                    if results.count > resultLimit {
                        Button("Show more results") { resultLimit += 100 }
                    }
                }
                .listStyle(.plain)
            }
        }
        .padding(24)
        .task(id: request) { [request] in
            let found = await Lexicon.dictionarySearch(language: request.language, query: request.submission.query)
            guard !Task.isCancelled else { return }
            matches = found
            completedRequest = request
            resultLimit = 100
        }
        .navigationTitle("Dictionary")
    }

    private func submitSearch() {
        submitted = Submission(query: query.trimmingCharacters(in: .whitespacesAndNewlines))
    }

}

struct EntryView: View {
    let entry: Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(entry.word).font(.title3)
            Text(entry.meaning)
            Text(entry.origin.rawValue).font(.caption).foregroundStyle(.secondary)
            Link(entry.citations.first ?? "Eldamo entry", destination: entry.source).font(.caption)
        }
    }
}


private struct EntryDetail: View {
    let entry: Entry
    let form: WordForm?
    let saved: Bool
    let toggleSaved: () -> Void
    let showPronunciation: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(entry.word).font(.largeTitle)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            Text(entry.meaning).font(.title3)
            if let form {
                Text([form.word, form.grammar, form.gloss, form.citation].filter { !$0.isEmpty }.joined(separator: " · "))
                    .foregroundStyle(.secondary)
            }
            WordPronunciationView(entry: entry)
            Text([entry.period, entry.speechLabel, entry.origin.rawValue, entry.category]
                .filter { !$0.isEmpty }.joined(separator: " · "))
                .foregroundStyle(.secondary)
            if !entry.mark.isEmpty {
                Link("Eldamo notation: \(entry.mark)",
                     destination: URL(string: "https://eldamo.org/general/terminology-and-notations.html")!)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if !entry.citations.isEmpty {
                        Text("References").font(.headline)
                        Text(entry.citations.joined(separator: " · ")).textSelection(.enabled)
                    }
                    if !entry.forms.isEmpty {
                        Text("Documented forms").font(.headline).padding(.top, 5)
                        ForEach(Array(entry.forms.enumerated()), id: \.offset) { _, form in
                            Text("\(form.word) · \(form.grammar) · \(form.citation)")
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Button(saved ? "Remove bookmark" : "Bookmark word",
                       systemImage: saved ? "bookmark.fill" : "bookmark", action: toggleSaved)
                Spacer()
                Button("\(entry.language.rawValue) pronunciation", systemImage: "speaker.wave.2",
                       action: showPronunciation)
                Spacer()
                Link("Open entry in Eldamo", destination: entry.source)
            }
        }
        .padding(24)
        .frame(width: 530, height: 450)
    }
}

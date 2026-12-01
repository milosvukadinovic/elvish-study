import SwiftUI

struct ReaderView: View {
    let language: Language
    let openEntry: (AnalysisMatch) -> Void
    @State private var passage = ""
    @State private var practicing = false
    @State private var revealed = false
    @State private var attempt = ""

    private var sample: Reading { .sample(for: language) }
    private var phraseMatches: [Entry] {
        var seen: Set<String> = []
        return ([passage] + passage.components(separatedBy: .newlines)).flatMap {
            Lexicon.shared.matchingPhrases($0, language: language, english: false)
        }.filter { seen.insert($0.id).inserted }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Elvish passage").font(.headline)
                Spacer()
                Button("Load practice passage") {
                    passage = sample.text
                    practicing = true
                    revealed = false
                    attempt = ""
                }
            }
            if Lexicon.shared.version.isEmpty {
                Text("The offline lexicon could not be loaded.").foregroundStyle(.secondary)
            }
            TextEditor(text: $passage)
                .accessibilityLabel("Elvish passage")
                .font(.title3)
                .frame(height: 100)
                .border(.quaternary)
            if practicing && !revealed {
                TextField("Your English reading", text: $attempt)
                    .textFieldStyle(.roundedBorder)
                Button("Reveal gloss and notes") { revealed = true }
                Spacer()
            } else if !words(in: passage).isEmpty {
                let practice = words(in: normalized(passage)) == words(in: normalized(sample.text))
                List {
                    if practice {
                        Section("Practice passage") {
                            Text(sample.english).font(.title2)
                            Text(sample.note)
                            Link("Source and commentary", destination: sample.source)
                        }
                    }
                    if !phraseMatches.isEmpty {
                        Section("Documented phrase gloss") {
                            ForEach(phraseMatches) { entry in
                                Button(entry.word) { openEntry(AnalysisMatch(entry: entry, form: nil)) }
                                Text(entry.meaning).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Section("Word and grammar lookup") {
                        ForEach(Array(words(in: passage).enumerated()), id: \.offset) { _, token in
                            let matches = Lexicon.shared.analyze(token, language: language)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(token).font(.headline)
                                if matches.isEmpty {
                                    Text("Unresolved").foregroundStyle(.secondary)
                                } else {
                                    ForEach(Array(matches.prefix(6).enumerated()), id: \.offset) { _, match in
                                        if let form = match.form {
                                            Text([form.grammar, form.gloss, form.citation]
                                                .filter { !$0.isEmpty }.joined(separator: " · "))
                                                .font(.caption)
                                        }
                                        Button(match.entry.word) { openEntry(match) }
                                        Text(match.entry.meaning).foregroundStyle(.secondary)
                                    }
                                    if matches.count > 6 {
                                        Text("Showing 6 of \(matches.count) analyses").font(.caption)
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
                .listStyle(.plain)
            } else {
                ContentUnavailableView("Read a passage", systemImage: "text.alignleft",
                                       description: Text("Paste text to look up individual words, or load an annotated example."))
            }
        }
        .padding(24)
        .onChange(of: passage) {
            if passage != sample.text { practicing = false }
        }
        .navigationTitle("Read")
    }
}

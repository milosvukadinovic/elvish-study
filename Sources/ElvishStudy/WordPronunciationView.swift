import AVFoundation
import SwiftUI

struct WordPronunciationView: View {
    let entry: Entry
    @State private var synthesizer = AVSpeechSynthesizer()
    @AppStorage("study.practiceVoice") private var practiceVoice = PracticeVoice.elvishInspired
    @AppStorage("study.practiceVoiceSlow") private var slowly = false
    @State private var voice: AVSpeechSynthesisVoice?

    var body: some View {
        if let pronunciation = WordPronunciation.forEntry(entry) {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(pronunciation.syllables).font(.headline)
                        .accessibilityLabel("Syllables and stress")
                    Text("/\(pronunciation.ipa)/").textSelection(.enabled)
                    Spacer()
                    Button("Play", systemImage: "speaker.wave.2") {
                        play(pronunciation)
                    }
                    .accessibilityLabel("Play practice voice")
                }
                HStack {
                    Picker("Voice", selection: $practiceVoice) {
                        ForEach(PracticeVoice.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .fixedSize()
                    Toggle("Slow", isOn: $slowly)
                    Spacer()
                }
                if let voice {
                    let locale = Locale.current.localizedString(forIdentifier: voice.language) ?? voice.language
                    Text("\(voice.name) · \(locale) system voice")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Text("Rule-based IPA. Capitals show stress. Synthetic audio is approximate.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .task(id: practiceVoice) {
                voice = practiceVoice.voice(for: entry.language)
            }
            .onChange(of: practiceVoice) {
                synthesizer.stopSpeaking(at: .immediate)
            }
            .onDisappear {
                synthesizer.stopSpeaking(at: .immediate)
            }
        } else {
            Text("Pronunciation preview unavailable for this form.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func play(_ pronunciation: WordPronunciation) {
        synthesizer.stopSpeaking(at: .immediate)
        let selectedVoice = practiceVoice.voice(for: entry.language)
        voice = selectedVoice
        synthesizer.speak(practiceVoice.utterance(word: entry.word, ipa: pronunciation.ipa,
                                                  language: entry.language, voice: selectedVoice, slowly: slowly))
    }
}

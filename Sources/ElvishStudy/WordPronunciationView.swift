import AVFoundation
import SwiftUI

struct WordPronunciationView: View {
    let entry: Entry
    @State private var synthesizer = AVSpeechSynthesizer()

    var body: some View {
        if let pronunciation = WordPronunciation.forEntry(entry) {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(pronunciation.syllables).font(.headline)
                        .accessibilityLabel("Syllables and stress")
                    Text("/\(pronunciation.ipa)/").textSelection(.enabled)
                    Spacer()
                    Button("Play practice voice", systemImage: "speaker.wave.2") {
                        play(pronunciation)
                    }
                }
                Text("Rule-based IPA. Capitals show stress. The synthetic voice is approximate.")
                    .font(.caption).foregroundStyle(.secondary)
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
        let text = NSAttributedString(
            string: entry.word,
            attributes: [.init(AVSpeechSynthesisIPANotationAttribute): pronunciation.ipa]
        )
        let utterance = AVSpeechUtterance(attributedString: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-GB")
        utterance.rate = 0.4
        synthesizer.speak(utterance)
    }
}

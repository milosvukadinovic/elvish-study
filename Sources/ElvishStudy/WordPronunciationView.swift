import AVFoundation
import SwiftUI

struct WordPronunciationView: View {
    let entry: Entry
    @State private var synthesizer = AVSpeechSynthesizer()
    @AppStorage("study.practiceVoice") private var practiceVoice = PracticeVoice.elvishInspired
    @AppStorage("study.practiceVoiceSlow") private var slowly = false
    @State private var voice: AVSpeechSynthesisVoice?
    @State private var auditionPlayer: AVAudioPlayer?
    @State private var auditionError = false

    var body: some View {
        if let pronunciation = WordPronunciation.forEntry(entry) {
            let clip = VoicePack.audition?.clip(for: entry, pronunciation: pronunciation)
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(pronunciation.syllables).font(.headline)
                        .accessibilityLabel("Syllables and stress")
                    Text("/\(pronunciation.ipa)/").textSelection(.enabled)
                    Spacer()
                    Button("Play", systemImage: "speaker.wave.2") {
                        if let clip { playAudition(clip) } else { play(pronunciation) }
                    }
                    .accessibilityLabel(clip == nil ? "Play practice voice" : "Play portable audition")
                }
                if clip != nil {
                    HStack {
                        Text("Portable voice audition").font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Button("Play system voice") { play(pronunciation) }
                    }
                }
                if auditionError {
                    Text("Couldn’t play the audition clip. You can still try the system voice.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                HStack {
                    Picker(clip == nil ? "Voice" : "System voice", selection: $practiceVoice) {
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
                auditionPlayer?.stop()
                synthesizer.stopSpeaking(at: .immediate)
            }
        } else {
            Text("Pronunciation preview unavailable for this form.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func playAudition(_ clip: VoicePack.Clip) {
        synthesizer.stopSpeaking(at: .immediate)
        auditionPlayer?.stop()
        do {
            let player = try VoicePack.player(for: clip, slowly: slowly)
            auditionPlayer = player
            auditionError = !player.play()
        } catch {
            auditionError = true
        }
    }

    private func play(_ pronunciation: WordPronunciation) {
        synthesizer.stopSpeaking(at: .immediate)
        auditionPlayer?.stop()
        let selectedVoice = practiceVoice.voice(for: entry.language)
        voice = selectedVoice
        synthesizer.speak(practiceVoice.utterance(word: entry.word, ipa: pronunciation.ipa,
                                                  language: entry.language, voice: selectedVoice, slowly: slowly))
    }
}

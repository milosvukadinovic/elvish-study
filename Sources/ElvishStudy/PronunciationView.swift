import AVFoundation
import SwiftUI

struct PronunciationView: View {
    let language: Language
    @State private var revealed = false
    @State private var exampleIndex = 0
    @State private var auditionPlayer: AVAudioPlayer?
    @State private var auditionError = false

    private struct Example {
        let word: String
        let meaning: String
        let cue: String
        let explanation: String
    }

    private var examples: [Example] {
        switch language {
        case .quenya: [
            Example(word: "elen", meaning: "star", cue: "EH-len",
                    explanation: "Stress the first syllable. Keep both e vowels clear."),
            Example(word: "lómë", meaning: "night", cue: "LOH-meh",
                    explanation: "Hold the ó longer. Pronounce the final ë as a separate vowel."),
            Example(word: "Namárië", meaning: "farewell", cue: "nah-MAH-ree-eh",
                    explanation: "Stress and lengthen má. Give i and ë separate syllables.")
        ]
        case .sindarin: [
            Example(word: "gil", meaning: "star", cue: "geel",
                    explanation: "Use a hard g, as in ‘go’, and a short, clear i vowel."),
            Example(word: "galadh", meaning: "tree", cue: "GAH-lahdh",
                    explanation: "Stress the first syllable. Dh sounds like the th in ‘this’."),
            Example(word: "dû", meaning: "night", cue: "dooo",
                    explanation: "Hold the u sound. The circumflex marks extra length in this one-syllable word.")
        ]
        }
    }

    private var example: Example { examples[exampleIndex] }

    private var recordingTitle: String {
        language == .quenya ? "Namárië" : "A Elbereth Gilthoniel"
    }

    private var recordingURL: URL {
        let file = language == .quenya ? "407reel-a-namarie" : "407reel-b-elbereth-gilthoniel"
        return URL(string: "https://www.tolkienestate.com/wp-content/uploads/2022/01/\(file).mp3")!
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("\(language.rawValue) pronunciation").font(.title2)
                GroupBox("Sound guide") {
                    VStack(alignment: .leading, spacing: 8) {
                        if language == .quenya {
                            Text("Keep a, e, i, o, and u clear. An acute accent lengthens a vowel. A final ë is pronounced.")
                            Text("Say c as k. Stress the first syllable of two-syllable words. In longer words, stress the second-to-last syllable if it has a long vowel, a diphthong, or is followed by two consonants. Otherwise stress the third-to-last syllable.")
                            Link("Eldamo’s Quenya pronunciation guide",
                                 destination: URL(string: "https://eldamo.org/intro-quenya/eldamo-intro-quenya-02.html")!)
                        } else {
                            Text("Say c as k, and g as in ‘go’. Say th as in ‘thin’, dh as in ‘this’, and ch as in Scottish ‘loch’.")
                            Text("For y, say ee while rounding your lips. An acute accent marks a long vowel. A circumflex in a monosyllable can mark extra length.")
                            Link("Eldamo’s Sindarin pronunciation guide",
                                 destination: URL(string: "https://eldamo.org/content/words/word-4127298049.html")!)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                }

                GroupBox("Read aloud") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(example.word).font(.largeTitle)
                        Text(example.meaning).foregroundStyle(.secondary)
                        if revealed {
                            Text(example.cue).font(.headline)
                            Text(example.explanation)
                            Text("The English spelling is an approximation. Capitals show stress.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        HStack {
                            Button("Reveal pronunciation") { revealed = true }.disabled(revealed)
                            Button("Next word") {
                                exampleIndex = (exampleIndex + 1) % examples.count
                                revealed = false
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                }

                if let pack = VoicePack.audition {
                    audition(for: pack)
                }
                GroupBox("Listen to Tolkien") {
                    VStack(alignment: .leading, spacing: 8) {
                        RecordingPlayer(title: recordingTitle, url: recordingURL)
                        Text("Listen to a short line, pause, then repeat it aloud. Listen again for the vowels and stresses.")
                        Link("Recording notes from the Tolkien Estate",
                             destination: URL(string: "https://www.tolkienestate.com/audio-visual/audio/")!)
                            .font(.caption)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                }
            }
            .padding(.vertical, 2)
        }
        .onDisappear { auditionPlayer?.stop() }
    }

    private func audition(for pack: VoicePack) -> some View {
        GroupBox(pack.displayName) {
            VStack(alignment: .leading, spacing: 8) {
                Text("One synthetic voice for both languages. These offline samples are for comparing the voice and checking pronunciation.")
                    .font(.caption).foregroundStyle(.secondary)
                ForEach(pack.clips.filter { $0.language == language }) { clip in
                    HStack {
                        Text(clip.word)
                        Text("/\(clip.ipa)/").foregroundStyle(.secondary)
                        Spacer()
                        Button("Play", systemImage: "play.fill") { play(clip) }
                            .accessibilityLabel("Play \(clip.word)")
                    }
                }
                if auditionError {
                    Text("Couldn’t play the audition clip.").font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
        }
    }

    private func play(_ clip: VoicePack.Clip) {
        auditionPlayer?.stop()
        do {
            let player = try VoicePack.player(for: clip)
            auditionPlayer = player
            auditionError = !player.play()
        } catch {
            auditionError = true
        }
    }
}

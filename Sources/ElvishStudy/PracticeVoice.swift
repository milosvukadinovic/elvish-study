import AVFoundation

enum PracticeVoice: String, CaseIterable {
    case elvishInspired = "Elvish-inspired"
    case classic = "Classic"

    func preferredLocales(for language: Language) -> [String] {
        switch (self, language) {
        case (.classic, _): ["en-GB"]
        case (.elvishInspired, .quenya): ["it-IT", "en-GB"]
        case (.elvishInspired, .sindarin): ["cy-GB", "en-GB"]
        }
    }

    func voice(for language: Language) -> AVSpeechSynthesisVoice? {
        let installed = AVSpeechSynthesisVoice.speechVoices()
        for locale in preferredLocales(for: language) {
            let candidate = AVSpeechSynthesisVoice(language: locale)
            let standard = candidate?.language == locale ? candidate : nil
            let upgraded = installed.filter {
                $0.language == locale && $0.quality != .default && (standard == nil || $0.name == standard?.name)
            }.max { $0.quality.rawValue < $1.quality.rawValue }
            if let voice = upgraded ?? standard { return voice }
        }
        return nil
    }

    func utterance(word: String, ipa: String, language: Language, voice: AVSpeechSynthesisVoice?,
                   slowly: Bool) -> AVSpeechUtterance {
        let text = NSAttributedString(
            string: word,
            attributes: [.init(AVSpeechSynthesisIPANotationAttribute): ipa]
        )
        let utterance = AVSpeechUtterance(attributedString: text)
        utterance.voice = voice
        switch self {
        case .elvishInspired:
            utterance.rate = slowly ? 0.34 : 0.43
            utterance.pitchMultiplier = language == .quenya ? 0.94 : 0.89
        case .classic:
            utterance.rate = slowly ? 0.34 : 0.4
        }
        return utterance
    }
}

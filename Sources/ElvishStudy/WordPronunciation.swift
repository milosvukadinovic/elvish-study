import Foundation

struct WordPronunciation {
    let ipa: String
    let syllables: String

    private struct Sound {
        let spelling: String
        let ipa: String
        let vowel: Bool
        let weight: Int
    }

    static func forEntry(_ entry: Entry) -> Self? {
        guard entry.suitableForSuggestions,
              !entry.mark.contains("?"), !entry.mark.contains("†"),
              entry.speech != "phrase" else { return nil }
        return make(entry.word, language: entry.language)
    }

    static func make(_ spelling: String, language: Language) -> Self? {
        let homographNumbers = CharacterSet(charactersIn: "¹²³⁴⁵⁶⁷⁸⁹⁰")
        let word = Array(spelling.precomposedStringWithCanonicalMapping.lowercased()
            .trimmingCharacters(in: homographNumbers))
        guard !word.isEmpty else { return nil }

        let quenya = language == .quenya
        let vowels: [Character: String] = [
            "a": quenya ? "a" : "ɑ", "e": "ɛ", "i": "i", "o": "ɔ", "u": "u",
            "ä": "a", "ë": "ɛ", "ö": "ɔ", "y": "y"
        ]
        let longVowels: [Character: Character] = ["á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ý": "y"]
        let overlongVowels: [Character: Character] = ["â": "a", "ê": "e", "î": "i", "ô": "o", "û": "u", "ŷ": "y"]
        let diphthongs: [String: String] = quenya
            ? ["ai": "ai̯", "au": "au̯", "oi": "oi̯", "ui": "ui̯", "eu": "ɛu̯", "iu": "iu̯"]
            : ["ai": "ɑi̯", "au": "ɑu̯", "aw": "ɑu̯", "ae": "ɑɛ̯", "ei": "ɛi̯",
               "oe": "ɔɛ̯", "ui": "ui̯"]
        let digraphs: [String: String] = quenya
            ? ["qu": "kw", "ny": "nj", "ty": "tj", "ly": "lj", "ry": "rj", "nw": "nw"]
            : ["ch": "x", "dh": "ð", "th": "θ", "ph": "f", "lh": "ɬ", "rh": "r̥", "wh": "ʍ"]
        let consonants: [Character: String] = [
            "b": "b", "c": "k", "d": "d", "f": "f", "g": "ɡ", "h": "h", "k": "k",
            "l": "l", "m": "m", "n": "n", "p": "p", "r": "r", "s": "s", "t": "t",
            "v": "v", "w": "w", "x": "ks", "ñ": "ŋ", "þ": "θ", "ð": "ð"
        ]

        func vowelBase(_ letter: Character) -> Character {
            longVowels[letter] ?? overlongVowels[letter] ?? letter
        }

        func isVowel(_ letter: Character) -> Bool {
            if letter == "y" || letter == "ý" || letter == "ŷ" { return !quenya }
            if quenya && overlongVowels[letter] != nil { return false }
            return vowels[vowelBase(letter)] != nil
        }

        var sounds: [Sound] = []
        var index = 0
        while index < word.count {
            let letter = word[index]
            let next = index + 1 < word.count ? word[index + 1] : nil
            let pair = next.map { String([letter, $0]) } ?? ""
            let afterPair = index + 2 < word.count ? word[index + 2] : nil
            let sound: Sound

            if !quenya, index == 0, letter == "i", let next, isVowel(next) {
                sound = Sound(spelling: "i", ipa: "j", vowel: false, weight: 1)
            } else if let ipa = diphthongs[pair], pair != "aw" || index + 2 == word.count {
                sound = Sound(spelling: pair, ipa: ipa, vowel: true, weight: 2)
            } else if isVowel(letter), let ipa = vowels[vowelBase(letter)] {
                let overlong = overlongVowels[letter] != nil
                let long = longVowels[letter] != nil || overlong
                sound = Sound(spelling: String(letter), ipa: ipa + (overlong ? "ːː" : long ? "ː" : ""),
                              vowel: true, weight: long ? 2 : 1)
            } else if let ipa = digraphs[pair] {
                let longPh = pair == "ph" && index > 0 && afterPair.map(isVowel) == true
                    && isVowel(word[index - 1])
                sound = Sound(spelling: pair, ipa: longPh ? "fː" : ipa, vowel: false,
                              weight: quenya || longPh ? 2 : 1)
            } else if pair == "ng" {
                guard index > 0 else { return nil }
                let final = index + 2 == word.count
                sound = Sound(spelling: pair, ipa: final ? "ŋ" : "ŋɡ", vowel: false,
                              weight: final ? 1 : 2)
            } else if quenya, letter == "y" {
                sound = Sound(spelling: "y", ipa: "j", vowel: false, weight: 1)
            } else if let ipa = consonants[letter] {
                // Sindarin medial f before a consonant varies by word.
                if !quenya, letter == "f", let next, !isVowel(next) { return nil }
                if quenya, letter == "þ" || letter == "ñ" || letter == "ð" { return nil }
                let value = switch (letter, next) {
                case ("f", nil) where !quenya: "v"
                case ("n", "c") where quenya: "ŋ"
                case ("n", "k") where quenya: "ŋ"
                case ("n", "c") where !quenya: "ŋ"
                case ("h", "t") where quenya:
                    index > 0 && ["e", "i", "ë", "é", "í"].contains(word[index - 1]) ? "ç" : "x"
                default: ipa
                }
                sound = Sound(spelling: String(letter), ipa: value, vowel: false, weight: letter == "x" ? 2 : 1)
            } else {
                return nil
            }
            sounds.append(sound)
            index += sound.spelling.count
        }

        let nuclei = sounds.indices.filter { sounds[$0].vowel }
        guard !nuclei.isEmpty,
              nuclei.count == 1 || !word.contains(where: { overlongVowels[$0] != nil }) else { return nil }

        // Keep one consonant with the following vowel and use the intervening
        // consonants' phonological weight to choose stress independently.
        var starts = [0]
        for (previous, next) in zip(nuclei, nuclei.dropFirst()) {
            starts.append(next - previous > 1 ? next - 1 : next)
        }
        let stressed: Int
        if nuclei.count <= 2 {
            stressed = 0
        } else {
            let penult = nuclei[nuclei.count - 2]
            let last = nuclei[nuclei.count - 1]
            let consonantWeight = sounds[(penult + 1)..<last].reduce(0) { $0 + $1.weight }
            stressed = nuclei.count - (sounds[penult].weight > 1 || consonantWeight >= 2 ? 2 : 3)
        }

        let chunks = zip(starts, starts.dropFirst() + [sounds.count]).map { sounds[$0..<$1] }
        let ipa = chunks.enumerated().map { offset, chunk in
            let prefix = chunks.count == 1 ? "" : offset == stressed ? "ˈ" : offset == 0 ? "" : "."
            return prefix + chunk.map(\.ipa).joined()
        }.joined()
        let syllables = chunks.enumerated().map { offset, chunk in
            let text = chunk.map(\.spelling).joined()
            return offset == stressed ? text.uppercased() : text
        }.joined(separator: "·")
        return Self(ipa: ipa, syllables: syllables)
    }
}

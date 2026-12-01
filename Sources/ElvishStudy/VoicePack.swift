import AVFoundation
import Foundation

struct VoicePack: Decodable {
    struct Clip: Decodable, Identifiable {
        let entryID: String
        let language: Language
        let word: String
        let ipa: String
        let file: String

        var id: String { entryID }
    }

    let schemaVersion: Int
    let voiceID: String
    let displayName: String
    let clips: [Clip]

    static let audition: VoicePack? = {
        guard let directory,
              let data = try? Data(contentsOf: directory.appendingPathComponent("manifest.json")),
              let pack = try? JSONDecoder().decode(VoicePack.self, from: data),
              pack.schemaVersion == 1 else { return nil }
        return pack
    }()

    private static let directory: URL? = {
        let relative = "VoicePacks/elven-audition-v1"
        let packaged = Bundle.main.resourceURL?
            .appendingPathComponent("ElvishStudy_ElvishStudy.bundle/\(relative)", isDirectory: true)
        if let packaged, FileManager.default.fileExists(atPath: packaged.path) { return packaged }
        return Bundle.module.resourceURL?.appendingPathComponent(relative, isDirectory: true)
    }()

    func clip(for entry: Entry, pronunciation: WordPronunciation) -> Clip? {
        clips.first {
            $0.entryID == entry.id && $0.language == entry.language
                && $0.word == entry.word && $0.ipa == pronunciation.ipa
        }
    }

    static func audioURL(for clip: Clip) -> URL? {
        guard clip.file == "\(clip.entryID).wav", clip.entryID.allSatisfy(\.isASCII),
              clip.entryID.allSatisfy(\.isNumber),
              let url = directory?.appendingPathComponent(clip.file),
              FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }

    static func player(for clip: Clip, slowly: Bool = false) throws -> AVAudioPlayer {
        guard let url = audioURL(for: clip) else { throw CocoaError(.fileNoSuchFile) }
        let player = try AVAudioPlayer(contentsOf: url)
        player.enableRate = true
        player.rate = slowly ? 0.75 : 1
        return player
    }
}

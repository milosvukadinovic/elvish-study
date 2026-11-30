import AVFoundation
import SwiftUI

struct RecordingPlayer: View {
    let title: String
    let url: URL

    @State private var player: AVPlayer?
    @State private var speed: Float = 1

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            if let player {
                TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                    controls(for: player)
                }
            } else {
                Button("Play recording", systemImage: "play.fill", action: start)
            }
        }
        .onChange(of: speed) {
            guard let player else { return }
            player.defaultRate = speed
            if player.rate != 0 { player.rate = speed }
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
    }

    @ViewBuilder
    private func controls(for player: AVPlayer) -> some View {
        if player.status == .failed || player.currentItem?.status == .failed {
            Text("Couldn’t load the recording. Check your connection and try again.")
                .foregroundStyle(.secondary)
            Button("Try again", action: start)
        } else {
            let status = player.timeControlStatus
            let requestedPlayback = status != .paused
            let elapsed = player.currentTime().seconds
            let duration = player.currentItem?.duration.seconds ?? .nan

            HStack {
                Button(requestedPlayback ? "Pause" : "Play",
                       systemImage: requestedPlayback ? "pause.fill" : "play.fill") {
                    if requestedPlayback {
                        player.pause()
                    } else {
                        if duration.isFinite, elapsed >= duration - 0.1 {
                            player.seek(to: .zero)
                        }
                        player.play()
                    }
                }
                Button("Back 5 seconds", systemImage: "gobackward.5") {
                    guard elapsed.isFinite else { return }
                    player.seek(to: CMTime(seconds: max(0, elapsed - 5), preferredTimescale: 600))
                }
                .disabled(!elapsed.isFinite || elapsed <= 0)
                Picker("Speed", selection: $speed) {
                    Text("0.75×").tag(Float(0.75))
                    Text("1×").tag(Float(1))
                }
                .fixedSize()
            }

            if status == .waitingToPlayAtSpecifiedRate {
                ProgressView("Buffering recording…").controlSize(.small)
            }
            if elapsed.isFinite, duration.isFinite, duration > 0 {
                ProgressView(value: min(max(0, elapsed), duration), total: duration)
                    .accessibilityLabel("Playback progress")
                Text("\(timeLabel(elapsed)) / \(timeLabel(duration))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func start() {
        player?.pause()
        let next = AVPlayer(url: url)
        next.defaultRate = speed
        player = next
        next.play()
    }

    private func timeLabel(_ seconds: Double) -> String {
        let whole = Int(seconds.rounded(.down))
        return String(format: "%d:%02d", whole / 60, whole % 60)
    }
}

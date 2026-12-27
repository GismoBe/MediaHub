import SwiftUI
import AVKit

enum PlayerRouter {
    static func play(
        urlString: String,
        title: String,
        engine: VideoPlayerType,
        openURL: OpenURLAction,
        onOpenInternal: (URL) -> Void,
        onExternalUnavailable: (String) -> Void
    ) {
        guard let streamURL = URL(string: urlString) else {
            onExternalUnavailable("Ongeldige stream-URL.")
            return
        }

        switch engine {
        case .infuse:
            if let encoded = urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
               let infuseURL = URL(string: "infuse://x-callback-url/play?url=\(encoded)") {
                openURL(infuseURL) { accepted in
                    if !accepted {
                        onExternalUnavailable("Infuse is niet geïnstalleerd op dit apparaat.")
                    }
                }
            }
        case .vlc:
            if let encoded = urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
               let vlcURL = URL(string: "vlc-x-callback://x-callback-url/stream?url=\(encoded)") {
                openURL(vlcURL) { accepted in
                    if !accepted {
                        onExternalUnavailable("VLC is niet geïnstalleerd op dit apparaat.")
                    }
                }
            }
        case .outplayer:
            if let encoded = urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
               let outplayerURL = URL(string: "outplayer://\(encoded)") {
                openURL(outplayerURL) { accepted in
                    if !accepted {
                        onExternalUnavailable("Outplayer is niet geïnstalleerd op dit apparaat.")
                    }
                }
            }
        case .native:
            openURL(streamURL) { accepted in
                if !accepted {
                    onExternalUnavailable("Native speler kon de stream niet openen.")
                }
            }
        case .aetherEngine:
            onOpenInternal(streamURL)
        }
    }
}

struct AetherSubtitleCue: Identifiable {
    let id = UUID()
    let start: TimeInterval
    let end: TimeInterval
    let text: String
}

struct AetherEnginePlayerView: View {
    let url: URL
    let title: String
    var subtitleURL: URL? = nil

    @Environment(\.dismiss) var dismiss
    @State private var player: AVPlayer?
    @State private var cues: [AetherSubtitleCue] = []
    @State private var currentSubtitleText: String = ""
    @State private var timeObserver: Any?

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.ignoresSafeArea()

            if let player = player {
                ZStack(alignment: .bottom) {
                    VideoPlayer(player: player)
                        .ignoresSafeArea()

                    if !currentSubtitleText.isEmpty {
                        Text(currentSubtitleText)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Color.black.opacity(0.65))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .padding(.horizontal, 24)
                            .padding(.bottom, 70)
                            .allowsHitTesting(false)
                    }
                }
            } else {
                ProgressView("AetherEngine laden...")
                    .tint(.white)
            }

            HStack {
                Button {
                    cleanup()
                    dismiss()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left")
                        Text("AetherEngine")
                            .font(.subheadline.weight(.semibold))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Spacer()

                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
        .onAppear {
            let avPlayer = AVPlayer(url: url)
            self.player = avPlayer
            avPlayer.play()

            let interval = CMTime(seconds: 0.2, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
            timeObserver = avPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { time in
                guard !cues.isEmpty else { return }
                let now = time.seconds
                if let match = cues.first(where: { now >= $0.start && now <= $0.end }) {
                    currentSubtitleText = match.text
                } else {
                    currentSubtitleText = ""
                }
            }
        }
        .task {
            if let subURL = subtitleURL {
                cues = await loadSubtitles(from: subURL)
            }
        }
        .onDisappear {
            cleanup()
        }
    }

    private func cleanup() {
        if let observer = timeObserver, let p = player {
            p.removeTimeObserver(observer)
            timeObserver = nil
        }
        player?.pause()
    }

    private func loadSubtitles(from url: URL) async -> [AetherSubtitleCue] {
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let content = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                return []
            }
            return parseSRT(content)
        } catch {
            print("Subtitle load error: \(error.localizedDescription)")
            return []
        }
    }

    private func parseSRT(_ raw: String) -> [AetherSubtitleCue] {
        let normalized = raw.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let blocks = normalized.components(separatedBy: "\n\n")
        var result: [AetherSubtitleCue] = []

        for block in blocks {
            let lines = block.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            guard let timeLineIndex = lines.firstIndex(where: { $0.contains("-->") }) else { continue }
            let timeParts = lines[timeLineIndex].components(separatedBy: "-->")
            guard timeParts.count == 2,
                  let start = parseTimestamp(timeParts[0]),
                  let end = parseTimestamp(timeParts[1]) else { continue }

            let textLines = lines[(timeLineIndex + 1)...]
            let text = textLines.joined(separator: "\n")
                .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)

            if !text.isEmpty {
                result.append(AetherSubtitleCue(start: start, end: end, text: text))
            }
        }
        return result
    }

    private func parseTimestamp(_ raw: String) -> TimeInterval? {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        let parts = cleaned.components(separatedBy: ":")
        guard parts.count == 3,
              let hours = Double(parts[0]),
              let minutes = Double(parts[1]),
              let seconds = Double(parts[2]) else { return nil }
        return hours * 3600 + minutes * 60 + seconds
    }
}

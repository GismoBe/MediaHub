import SwiftUI
import AVKit

enum VideoPlayerType: String, CaseIterable, Identifiable {
    case aetherEngine = "AetherEngine (In-app)"
    case infuse = "Infuse"
    case vlc = "VLC"
    case outplayer = "Outplayer"
    case native = "Native"

    var id: String { rawValue }
}

enum PlayerRouter {
    private static func encode(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    static func play(
        urlString: String,
        title: String,
        engine: VideoPlayerType,
        openURL: OpenURLAction,
        onOpenInternal: (URL) -> Void,
        onExternalUnavailable: @escaping (String) -> Void
    ) {
        guard let streamURL = URL(string: urlString) else {
            onExternalUnavailable("Ongeldige stream-URL.")
            return
        }

        switch engine {
        case .infuse:
            let encoded = encode(urlString)
            if let infuseURL = URL(string: "infuse://x-callback-url/play?url=\(encoded)") {
                openURL(infuseURL) { accepted in
                    if !accepted {
                        onExternalUnavailable("Infuse is niet geïnstalleerd op dit apparaat.")
                    }
                }
            }
        case .vlc:
            let encoded = encode(urlString)
            if let vlcURL = URL(string: "vlc-x-callback://x-callback-url/stream?url=\(encoded)") {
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
            // Native Player: nativeplayer://x-callback-url/play?url=...&filename=...
            var link = "nativeplayer://x-callback-url/play?url=\(encode(urlString))"
            link += "&filename=\(encode(title))"
            guard let nativeURL = URL(string: link) else {
                onExternalUnavailable("Ongeldige stream-URL.")
                return
            }
            openURL(nativeURL) { accepted in
                if !accepted {
                    onExternalUnavailable("Native Player is niet geïnstalleerd op dit apparaat.")
                }
            }
        case .aetherEngine:
            onOpenInternal(streamURL)
        }
    }
}

private struct SubtitleCue {
    let start: TimeInterval
    let end: TimeInterval
    let text: String
}

/// Interne AVPlayer-view met ondersteuning voor eigen ondertitelstijl uit SubtitlesSettingsView.
struct AetherEnginePlayerView: View {
    let url: URL
    let title: String
    var subtitleURL: URL? = nil

    @Environment(\.dismiss) var dismiss
    @AppStorage("useOpenSubtitlesAddon") private var subtitlesEnabled: Bool = true
    @AppStorage("subtitleSize") private var selectedSize: String = "Normal"
    @AppStorage("subtitleColor") private var selectedColor: String = "White"
    @AppStorage("subtitleOutline") private var selectedOutline: String = "Thin"
    @AppStorage("subtitleBackground") private var selectedBackground: String = "None"
    @AppStorage("subtitlePosition") private var selectedPosition: String = "Normal"

    @State private var player: AVPlayer?
    @State private var subtitleCues: [SubtitleCue] = []
    @State private var currentSubtitleText: String = ""
    @State private var timeObserver: Any?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let player {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
            } else {
                ProgressView("Stream laden...")
                    .tint(.white)
                    .foregroundColor(.white)
            }

            // Ondertitel-overlay met live stijlinstellingen
            if subtitlesEnabled && !currentSubtitleText.isEmpty {
                VStack {
                    Spacer()
                    Text(currentSubtitleText)
                        .font(.system(size: subtitleFontSize, weight: .semibold))
                        .foregroundStyle(subtitleColor)
                        .multilineTextAlignment(.center)
                        .shadow(color: .black.opacity(subtitleOutlineOpacity), radius: subtitleOutlineRadius)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(subtitleBackgroundOpacity))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .padding(.horizontal, 24)
                        .padding(.bottom, subtitleBottomPadding)
                }
                .allowsHitTesting(false)
            }

            // Sluitknop linksboven
            VStack {
                HStack {
                    Button {
                        cleanup()
                        dismiss()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.left")
                            Text("Sluiten")
                                .font(.subheadline.weight(.semibold))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(MHFlatButtonStyle())
                    .padding(.leading, 16)
                    .padding(.top, 12)

                    Spacer()
                }
                Spacer()
            }
        }
        .onAppear {
            let avPlayer = AVPlayer(url: url)
            self.player = avPlayer
            avPlayer.play()

            if subtitlesEnabled, let subURL = subtitleURL {
                Task { await loadSubtitles(from: subURL) }
            }

            let interval = CMTime(seconds: 0.25, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
            timeObserver = avPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { time in
                let seconds = time.seconds
                if let match = subtitleCues.first(where: { seconds >= $0.start && seconds <= $0.end }) {
                    currentSubtitleText = match.text
                } else {
                    currentSubtitleText = ""
                }
            }
        }
        .onDisappear {
            cleanup()
        }
    }

    private func cleanup() {
        if let observer = timeObserver {
            player?.removeTimeObserver(observer)
            timeObserver = nil
        }
        player?.pause()
        player = nil
    }

    private func loadSubtitles(from url: URL) async {
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let raw = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                return
            }
            subtitleCues = parseSubtitles(raw)
        } catch {
            print("Subtitle load error: \(error.localizedDescription)")
        }
    }

    /// Simpele parser voor SRT en VTT bestanden.
    private func parseSubtitles(_ content: String) -> [SubtitleCue] {
        let normalized = content.replacingOccurrences(of: "\r\n", with: "\n")
        let blocks = normalized.components(separatedBy: "\n\n")
        var result: [SubtitleCue] = []

        for block in blocks {
            let lines = block.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            guard let timeLineIndex = lines.firstIndex(where: { $0.contains("-->") }) else { continue }
            let timeParts = lines[timeLineIndex].components(separatedBy: "-->")
            guard timeParts.count == 2,
                  let start = parseTimestamp(timeParts[0]),
                  let end = parseTimestamp(timeParts[1]) else { continue }

            let textLines = lines.dropFirst(timeLineIndex + 1)
            let rawText = textLines.joined(separator: "\n")
            let cleanText = rawText.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)

            if !cleanText.isEmpty {
                result.append(SubtitleCue(start: start, end: end, text: cleanText))
            }
        }
        return result
    }

    private func parseTimestamp(_ string: String) -> TimeInterval? {
        let cleaned = string
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
            .components(separatedBy: " ").first ?? ""
        let parts = cleaned.components(separatedBy: ":")
        guard parts.count == 3,
              let hours = Double(parts[0]),
              let minutes = Double(parts[1]),
              let seconds = Double(parts[2]) else {
            if parts.count == 2,
               let minutes = Double(parts[0]),
               let seconds = Double(parts[1]) {
                return minutes * 60 + seconds
            }
            return nil
        }
        return hours * 3600 + minutes * 60 + seconds
    }

    // MARK: - Stijlinstellingen uit SubtitlesSettingsView
    private var subtitleFontSize: CGFloat {
        switch selectedSize {
        case "Small": return 14
        case "Medium small": return 16
        case "Large": return 22
        case "Larger": return 25
        case "Huge": return 28
        default: return 19
        }
    }

    private var subtitleColor: Color {
        switch selectedColor {
        case "Yellow": return .yellow
        case "Cyan": return .cyan
        case "Green": return .green
        default: return .white
        }
    }

    private var subtitleOutlineRadius: CGFloat {
        switch selectedOutline {
        case "None": return 0
        case "Thin": return 1.5
        case "Medium": return 3
        case "Thick": return 5
        case "Heavy": return 7
        default: return 1.5
        }
    }

    private var subtitleOutlineOpacity: Double {
        selectedOutline == "None" ? 0 : 0.95
    }

    private var subtitleBackgroundOpacity: Double {
        switch selectedBackground {
        case "25%": return 0.25
        case "50%": return 0.50
        case "75%": return 0.75
        case "Solid": return 1.0
        default: return 0.0
        }
    }

    private var subtitleBottomPadding: CGFloat {
        switch selectedPosition {
        case "Bottom": return 44
        case "Higher": return 120
        case "Highest": return 165
        default: return 78
        }
    }
}

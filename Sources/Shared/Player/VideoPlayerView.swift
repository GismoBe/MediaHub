import SwiftUI
import AetherEngine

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

private struct MHCue {
    let start: TimeInterval
    let end: TimeInterval
    let text: String
}

/// Interne AVPlayer-view met ondersteuning voor eigen ondertitelstijl uit SubtitlesSettingsView.
struct AetherEnginePlayerView: View {
    let url: URL
    let title: String
    var subtitleURL: URL? = nil
    var subtitles: [SubtitleTrack] = []
    var quality = ""
    var info = ""

    @State private var delay = 0.0          // ondertitels later (+) of eerder (-)
    @AppStorage("subtitlesLanguage") private var wantedLanguage = "Off"

    @State private var choice = ""          // "", "ext:<url>" of "emb:<nummer>"
    @State private var showIntro = true

    @Environment(\.dismiss) var dismiss
    @AppStorage("useOpenSubtitlesAddon") private var subtitlesEnabled: Bool = true
    @AppStorage("subtitleSize") private var selectedSize: String = "Normal"
    @AppStorage("subtitleColor") private var selectedColor: String = "White"
    @AppStorage("subtitleOutline") private var selectedOutline: String = "Thin"
    @AppStorage("subtitleBackground") private var selectedBackground: String = "None"
    @AppStorage("subtitlePosition") private var selectedPosition: String = "Normal"

    @State private var engine: AetherEngine?
    @State private var failure: String?
    @State private var subtitleCues: [MHCue] = []
    @State private var currentSubtitleText: String = ""

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let engine {
                AetherPlayerSurface(engine: engine)
                    .ignoresSafeArea()
                MHPlayerControls(engine: engine, clock: engine.clock, title: title,
                                 subtitles: subtitles, choice: choice, onChoose: choose,
                                 info: info, wanted: wantedLanguage, delay: $delay,
                                 onTime: { showSubtitle(at: $0 - delay) }, onClose: close)
            } else if let failure {
                Text(failure).foregroundStyle(.white).padding(40)
            } else {
                ProgressView("Stream laden...")
                    .tint(.white)
                    .foregroundColor(.white)
            }

            // Ondertitel-overlay met live stijlinstellingen
            if !currentSubtitleText.isEmpty {
                VStack {
                    Spacer()
                    Text(currentSubtitleText)
                        .font(.system(size: subtitleFontSize * tvScale, weight: .semibold))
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

            // "Nu te zien"-scherm tot het beeld er is
            if showIntro && failure == nil {
                ZStack {
                    MHBackground()
                    VStack(spacing: 18) {
                        Text(tr("NOW SHOWING"))
                            .font(.caption.weight(.heavy))
                            .tracking(8)
                        Text(title)
                            .font(.largeTitle.weight(.heavy))
                            .multilineTextAlignment(.center)
                        if !quality.isEmpty {
                            Text(quality).font(.headline.weight(.heavy))
                        }
                        ProgressView().tint(.white)
                    }
                    .foregroundStyle(.white)
                    .padding(60)
                }
                .transition(.opacity)
                .allowsHitTesting(false)
            }
        }
        .task { await start() }
        .onDisappear { engine?.stop() }
    }

    #if os(tvOS)
    private let tvScale: CGFloat = 2.2   // leesbaar vanaf de zetel
    #else
    private let tvScale: CGFloat = 1
    #endif

    private func start() async {
        if subtitlesEnabled, let subURL = subtitleURL { choose("ext:" + subURL.absoluteString) }
        do {
            let newEngine = try AetherEngine()
            engine = newEngine
            try await newEngine.load(url: url)
            newEngine.play()
            try await Task.sleep(for: .seconds(1.5))
            withAnimation(.easeOut(duration: 0.4)) { showIntro = false }
        } catch is CancellationError {
        } catch {
            engine?.stop()
            engine = nil
            failure = "Afspelen mislukt: \(error.localizedDescription)"
        }
    }

    private func choose(_ value: String) {
        choice = value
        currentSubtitleText = ""
        subtitleCues = []
        engine?.clearSubtitle()
        if value.hasPrefix("ext:os:") {
            Task {
                if let link = await OpenSubtitlesAccount.downloadLink(String(value.dropFirst(4))) {
                    await loadSubtitles(from: link)
                }
            }
        } else if value.hasPrefix("ext:"), let link = URL(string: String(value.dropFirst(4))) {
            Task { await loadSubtitles(from: link) }
        } else if value.hasPrefix("emb:"), let id = Int(value.dropFirst(4)) {
            engine?.selectSubtitleTrack(index: id)
        }
    }

    private func showSubtitle(at seconds: Double) {
        guard choice.hasPrefix("emb:") else {
            currentSubtitleText = subtitleCues.first { seconds >= $0.start && seconds <= $0.end }?.text ?? ""
            return
        }
        // Ondertitels uit het videobestand zelf (alleen tekst, geen plaatjes)
        let cues = engine?.subtitleCues.filter { seconds >= $0.startTime && seconds <= $0.endTime } ?? []
        currentSubtitleText = cues.compactMap { cue -> String? in
            switch cue.body {
            case .text(let text): return text
            case .richText(let runs): return runs.map(\.text).joined()
            case .image: return nil
            }
        }.joined(separator: "\n")
    }

    private func close() {
        engine?.stop()
        dismiss()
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
    private func parseSubtitles(_ content: String) -> [MHCue] {
        let normalized = content.replacingOccurrences(of: "\r\n", with: "\n")
        let blocks = normalized.components(separatedBy: "\n\n")
        var result: [MHCue] = []

        for block in blocks {
            let lines = block.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            guard let timeLineIndex = lines.firstIndex(where: { $0.contains("-->") }) else { continue }
            let timeParts = lines[timeLineIndex].components(separatedBy: "-->")
            guard timeParts.count == 2,
                  let start = parseTimestamp(timeParts[0]),

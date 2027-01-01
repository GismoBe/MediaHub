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
    var progressKey = ""
    var onNext: (() -> Void)? = nil
    var onZap: ((Int) -> Void)? = nil   // live tv: +1 volgende, -1 vorige

    @State private var remaining = Double.infinity
    @State private var nextCancelled = false
    @State private var nextStarted = false
    @FocusState private var nextFocused: Bool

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
    @State private var subtitleImages: [SubtitleImage] = []
    @AppStorage("losslessAudio") private var losslessAudio = false
    @Environment(\.openURL) private var openURL
    @State private var vlcMissing = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let engine {
                AetherPlayerSurface(engine: engine)
                    .ignoresSafeArea()
                    // Fout tijdens het kijken: ook dan naar VLC
                    .onReceive(engine.$state) { state in
                        if case .error(let message) = state { fail(message) }
                    }
                MHPlayerControls(engine: engine, clock: engine.clock, title: title,
                                 subtitles: subtitles, choice: choice, onChoose: choose,
                                 info: info, wanted: wantedLanguage, delay: $delay,
                                 onTime: {
                                     showSubtitle(at: $0 - delay)
                                     if engine.duration > 60 { remaining = engine.duration - engine.clock.currentTime }
                                 }, onClose: close, onZap: onZap)
            } else if let failure {
                VStack(spacing: 30) {
                    Text(failure)
                    if vlcMissing { Text(tr("VLC is not installed on this device.")) }
                    if let stopped = PlaybackProgress.position(for: progressKey) {
                        Text("\(tr("You stopped at")) \(Int(stopped) / 60):\(String(format: "%02d", Int(stopped) % 60))")
                    }
                    Button(tr("Open in VLC")) { openInVLC() }
                    Button(tr("Klaar")) { dismiss() }
                }
                .foregroundStyle(.white)
                .padding(40)
            } else {
                ProgressView("Stream laden...")
                    .tint(.white)
                    .foregroundColor(.white)
            }

            // Beeldondertitels (PGS), geplaatst zoals in het bestand
            GeometryReader { geo in
                ForEach(subtitleImages.indices, id: \.self) { i in
                    let image = subtitleImages[i]
                    let canvas = image.canvasSize
                    let height = canvas.width > 0 ? geo.size.width * canvas.height / canvas.width : geo.size.height
                    let top = (geo.size.height - height) / 2
                    Image(decorative: image.cgImage, scale: 1)
                        .resizable()
                        .frame(width: image.position.width * geo.size.width,
                               height: image.position.height * height)
                        .position(x: image.position.midX * geo.size.width,
                                  y: top + image.position.midY * height)
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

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

            if let onNext, let engine, !nextCancelled, remaining <= 20 {
                HStack(spacing: 20) {
                    Button("\(tr("Next episode")) (\(Int(max(0, remaining))))") { startNext(onNext) }
                        .focused($nextFocused)
                    Button(tr("Annuleer")) { nextCancelled = true }
                }
                .padding(60)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .onAppear { nextFocused = true }
                .onChange(of: remaining) { _, _ in
                    if remaining <= 1 { startNext(onNext) }
                }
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
        .onDisappear {
            saveProgress()
            engine?.stop()
        }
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
            var options = LoadOptions()
            if losslessAudio { options.audioBridgeMode = .lossless }
            try await newEngine.load(url: url, startPosition: PlaybackProgress.position(for: progressKey),
                                     options: options)
            newEngine.play()
            try await Task.sleep(for: .seconds(1.5))
            withAnimation(.easeOut(duration: 0.4)) { showIntro = false }
            while !Task.isCancelled {
                try await Task.sleep(for: .seconds(5))
                saveProgress()
            }
        } catch is CancellationError {
        } catch {
            fail(error.localizedDescription)
        }
    }

    private func fail(_ message: String) {
        guard failure == nil else { return }
        saveProgress()
        engine?.stop()
        engine = nil
        currentSubtitleText = ""
        subtitleImages = []
        failure = "Afspelen mislukt: \(message)"
        openInVLC()
    }

    private func openInVLC() {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        func encode(_ text: String) -> String {
            text.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
        }
        var link = "vlc-x-callback://x-callback-url/stream?url=" + encode(url.absoluteString)
        if choice.hasPrefix("ext:http") { link += "&sub=" + encode(String(choice.dropFirst(4))) }
        guard let target = URL(string: link) else { return }
        openURL(target) { accepted in vlcMissing = !accepted }
    }

    private func choose(_ value: String) {
        choice = value
        currentSubtitleText = ""
        subtitleCues = []
        subtitleImages = []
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
        // Ondertitels uit het videobestand zelf: tekst en beeld
        let cues = engine?.subtitleCues.filter { seconds >= $0.startTime && seconds <= $0.endTime } ?? []
        subtitleImages = cues.compactMap { cue -> SubtitleImage? in
            if case .image(let image) = cue.body { return image }
            return nil
        }
        currentSubtitleText = cues.compactMap { cue -> String? in
            switch cue.body {
            case .text(let text): return text
            case .richText(let runs): return runs.map(\.text).joined()
            case .image: return nil
            }
        }.joined(separator: "\n")
    }

    private func startNext(_ action: () -> Void) {
        guard !nextStarted else { return }
        nextStarted = true
        saveProgress()
        action()
    }

    private func saveProgress() {
        guard let engine else { return }
        PlaybackProgress.save(engine.clock.currentTime, duration: engine.duration, for: progressKey)
    }

    private func close() {
        saveProgress()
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
                  let end = parseTimestamp(timeParts[1]) else { continue }

            let textLines = lines.dropFirst(timeLineIndex + 1)
            let rawText = textLines.joined(separator: "\n")
            let cleanText = rawText.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)

            if !cleanText.isEmpty {
                result.append(MHCue(start: start, end: end, text: cleanText))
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

/// Bediening boven het beeld: de engine levert zelf geen knoppen.
private struct MHPlayerControls: View {
    @ObservedObject var engine: AetherEngine
    @ObservedObject var clock: PlaybackClock
    let title: String
    let subtitles: [SubtitleTrack]
    let choice: String
    let onChoose: (String) -> Void
    let info: String
    let wanted: String
    @Binding var delay: Double
    let onTime: (Double) -> Void
    let onClose: () -> Void
    var onZap: ((Int) -> Void)? = nil

    @State private var visible = true
    @State private var showAudio = false
    @State private var activity = 0
    @FocusState private var focusedRow: String?

    var body: some View {
        ZStack(alignment: .bottom) {
            // Vangt de afstandsbediening of aanraking op
            if !showAudio {
            Button {
                engine.togglePlayPause()
                wake()
            } label: {
                Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
            }
            .buttonStyle(MHFlatButtonStyle())
            #if os(tvOS)
            .onMoveCommand { direction in
                switch direction {
                case .left: if onZap == nil { skip(-10) } else { showAudio = true; wake() }
                case .right: if onZap == nil { skip(10) } else { showAudio = true; wake() }
                case .down: if let onZap { onZap(1) } else { showAudio = true; wake() }
                case .up: if let onZap { onZap(-1) } else { showAudio = true; wake() }
                default: wake()
                }
            }
            #endif
            }

            if !showAudio && (visible || engine.state == .paused) {
                VStack(alignment: .leading, spacing: 16) {
                    Text(title).font(.headline).lineLimit(1)
                    ProgressView(value: min(max(clock.currentTime, 0), max(engine.duration, 1)),
                                 total: max(engine.duration, 1))
                        .tint(.white)
                    HStack(spacing: 24) {
                        Image(systemName: engine.state == .paused ? "play.fill" : "pause.fill")
                        Text(timeText(clock.currentTime))
                        Spacer()
                        Text(timeText(engine.duration))
                    }
                    .font(.caption.monospacedDigit())

                    #if !os(tvOS)
                    HStack(spacing: 30) {
                        Button("Sluiten") { onClose() }
                        Button("-10 s") { skip(-10) }
                        Button("+10 s") { skip(10) }
                        Button("Audio & CC") { showAudio.toggle() }
                    }
                    #endif
                }
                .foregroundStyle(.white)
                .padding(40)
                .background(LinearGradient(colors: [.clear, .black.opacity(0.85)],
                                           startPoint: .top, endPoint: .bottom))
            }
            if showAudio { panel }
        }
        .ignoresSafeArea()
        #if os(tvOS)
        .onPlayPauseCommand { engine.togglePlayPause(); wake() }
        .onExitCommand {
            if showAudio { showAudio = false } else { onClose() }
        }
        #endif
        .onChange(of: clock.sourceTime) { _, time in onTime(time) }
        .task(id: activity) {
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { visible = false }
        }
    }

    private var missingLanguage: Bool {
        guard let code = OpenSubtitlesService.languageCode(for: wanted) else { return false }
        return !subtitles.contains { $0.lang == code }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(tr("Picture, audio and subtitles")).font(.headline.weight(.heavy))
            Text(title).font(.caption).opacity(0.85).lineLimit(1)
            if !info.isEmpty { Text(info).font(.caption2).opacity(0.7).lineLimit(2) }
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    section("AUDIO", "waveform")
                    ForEach(engine.audioTracks) { track in
                        row("a\(track.id)", track.name, selected: engine.activeAudioTrackIndex == track.id) {
                            engine.selectAudioTrack(index: track.id)
                        }
                    }
                    section(tr("Subtitles").uppercased(), "captions.bubble")
                    if missingLanguage {
                        Text(tr("No subtitles found in your language.")).font(.caption2).foregroundStyle(.yellow)
                    }
                    row("off", tr("Off"), selected: choice.isEmpty) { onChoose("") }
                    ForEach(Array(subtitles.prefix(6).enumerated()), id: \.element.id) { n, sub in
                        row("x" + sub.id, "\(languageName(sub.lang)) \(n + 1) (OpenSubtitles)",
                            selected: choice == "ext:" + sub.url) { onChoose("ext:" + sub.url) }
                    }
                    ForEach(engine.subtitleTracks) { track in
                        row("e\(track.id)", track.name, selected: choice == "emb:\(track.id)") {
                            onChoose("emb:\(track.id)")
                        }
                    }
                    if !choice.isEmpty {
                        Text(tr("Timing") + String(format: ": %+.1f s", delay)).font(.caption2).opacity(0.7).padding(.top, 10)
                        row("early", tr("Show subtitles earlier"), selected: false) { delay -= 0.5 }
                        row("late", tr("Show subtitles later"), selected: false) { delay += 0.5 }
                    }
                }
                .padding(12)
            }
        }
        .padding(28)
        .foregroundStyle(.white)
        .frame(maxWidth: 620)
        .background(Color(hex: "#2B3A63").opacity(0.82), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.35), lineWidth: 1))
        .padding(50)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
        #if os(tvOS)
        .focusSection()
        #endif
        .task {
            try? await Task.sleep(for: .milliseconds(150))
            focusedRow = "off"
        }
    }

    private func languageName(_ code: String) -> String {
        Locale(identifier: tr("en")).localizedString(forLanguageCode: code)?.capitalized ?? code.uppercased()
    }

    private func section(_ text: String, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Rectangle().fill(.white.opacity(0.25)).frame(height: 1)
            Label(text, systemImage: icon).font(.caption2.weight(.heavy)).tracking(2).opacity(0.75)
        }
        .padding(.top, 16)
    }

    private func row(_ id: String, _ text: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            MHPanelRow(text: text, selected: selected)
        }
        .buttonStyle(MHFlatButtonStyle())
        .focused($focusedRow, equals: id)
    }

    private func wake() {
        visible = true
        activity += 1
    }

    private func skip(_ seconds: Double) {
        wake()
        let target = max(0, clock.currentTime + seconds)
        Task { await engine.seek(to: target) }
    }

    private func timeText(_ seconds: Double) -> String {
        let t = Int(max(0, seconds.isFinite ? seconds : 0))
        return String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60)
    }
}

private struct MHPanelRow: View {
    let text: String
    let selected: Bool
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: selected ? "checkmark.square.fill" : "square")
            Text(text).lineLimit(1)
            Spacer()
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(isFocused ? Color.black : .white)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(isFocused ? Color.white : .clear, in: RoundedRectangle(cornerRadius: 10))
    }
}

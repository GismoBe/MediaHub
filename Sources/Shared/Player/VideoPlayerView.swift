import SwiftUI
import KSPlayer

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
            // Gebruikt nu KSPlayer als interne all-in-one speler
            onOpenInternal(streamURL)
        }
    }
}

/// Interne KSPlayer-view (ondersteunt AVPlayer + FFmpeg/Metal, HDR, Dolby en ingebouwde/externe ondertitels).
/// Behoudt de naam AetherEnginePlayerView zodat DetailView.swift zonder wijzigingen blijft werken.
struct AetherEnginePlayerView: View {
    let url: URL
    let title: String
    var subtitleURL: URL? = nil

    @Environment(\.dismiss) var dismiss
    @StateObject private var playerCoordinator = KSVideoPlayer.Coordinator()

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.ignoresSafeArea()

            KSVideoPlayer(
                coordinator: playerCoordinator,
                url: url,
                options: makeOptions()
            )
            .ignoresSafeArea()

            Button {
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
            .buttonStyle(.plain)
            .padding(.leading, 16)
            .padding(.top, 12)
        }
    }

    private func makeOptions() -> KSOptions {
        let options = KSOptions()
        // Combineer hardwarematige AVPlayer (voor Dolby Vision / Atmos) met FFmpeg als fallback
        options.playerTypes = [KSAVPlayer.self, KSMEPlayer.self]
        options.isAutoPlay = true

        // Koppel externe ondertitel (bijv. OpenSubtitles .srt / .vtt) als die is meegegeven
        if let subURL = subtitleURL {
            options.subtitleDataSource = URLSubtitleDataSource(url: subURL)
        }

        return options
    }
}

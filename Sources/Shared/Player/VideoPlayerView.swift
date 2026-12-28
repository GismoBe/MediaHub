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
            // Tijdelijk via ingebouwde AVPlayer tot Xcode 27 beschikbaar is op GitHub Actions
            onOpenInternal(streamURL)
        }
    }
}

/// Interne AVPlayer-view als tijdelijke, stabiele vervanger.
struct AetherEnginePlayerView: View {
    let url: URL
    let title: String
    var subtitleURL: URL? = nil

    @Environment(\.dismiss) var dismiss
    @State private var player: AVPlayer?

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.ignoresSafeArea()

            if let player {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
            } else {
                ProgressView("Stream laden...")
                    .tint(.white)
                    .foregroundColor(.white)
            }

            Button {
                player?.pause()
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
        .onAppear {
            let avPlayer = AVPlayer(url: url)
            self.player = avPlayer
            avPlayer.play()
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
    }
}

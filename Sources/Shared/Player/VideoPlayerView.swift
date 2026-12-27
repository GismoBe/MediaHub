import SwiftUI
import AVKit

enum VideoPlayerType: String, CaseIterable, Identifiable {
    case aetherEngine = "AetherEngine (Intern)"
    case nativePlayer = "Native Player (Extern)"
    case infuse = "Infuse (Extern)"

    var id: String { rawValue }
}

class PlayerRouter {
    @MainActor
    static func play(
        urlString: String,
        title: String,
        engine: VideoPlayerType,
        openURL: OpenURLAction,
        onOpenInternal: (URL) -> Void,
        onExternalUnavailable: @escaping (String) -> Void
    ) {
        guard let encodedURL = urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let streamURL = URL(string: urlString) else {
            return
        }
        let encodedTitle = title.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""

        switch engine {
        case .infuse:
            if let infuseURL = URL(string: "infuse://x-callback-url/play?url=\(encodedURL)&filename=\(encodedTitle)") {
                openURL(infuseURL) { accepted in
                    if !accepted {
                        onExternalUnavailable("Infuse kon niet worden geopend. Controleer of de app geïnstalleerd is.")
                    }
                }
            }

        case .nativePlayer:
            // Aanbevolen full-form deep link voor Native Player (tvOS) v1.1.3+
            if let nativeURL = URL(string: "nativeplayer://x-callback-url/play?url=\(encodedURL)&filename=\(encodedTitle)") {
                openURL(nativeURL) { accepted in
                    if !accepted {
                        onExternalUnavailable("Native Player kon niet worden geopend. Controleer of Native Player (tvOS) geïnstalleerd is.")
                    }
                }
            }

        case .aetherEngine:
            onOpenInternal(streamURL)
        }
    }
}

struct AetherEnginePlayerView: View {
    let url: URL
    let title: String
    @Environment(\.dismiss) var dismiss
    @State private var player: AVPlayer?

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.ignoresSafeArea()

            if let player = player {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
            } else {
                ProgressView("AetherEngine laden...")
                    .tint(.white)
            }

            HStack {
                Button {
                    player?.pause()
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
                .foregroundStyle(.white)
                Spacer()
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.black.opacity(0.45))
                    .clipShape(Capsule())
            }
            .padding()
        }
        .onAppear {
            let newPlayer = AVPlayer(url: url)
            self.player = newPlayer
            newPlayer.play()
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
    }
}

import SwiftUI

struct MediaDetailView: View {
    let item: MediaItem
    @ObservedObject var cinemeta: CinemetaService
    @Environment(\.openURL) var openURL
    @AppStorage("defaultVideoPlayer") private var defaultPlayerRaw: String = VideoPlayerType.aetherEngine.rawValue

    @State private var detailedItem: MediaItem?
    @State private var activeStreamURL: URL?
    @State private var showPlayer = false
    @State private var showInfoAlert = false
    @State private var alertMessage = ""

    private var current: MediaItem { detailedItem ?? item }
    private var selectedPlayer: VideoPlayerType {
        VideoPlayerType(rawValue: defaultPlayerRaw) ?? .aetherEngine
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Hero Backdrop + Poster Header
                ZStack(alignment: .bottomLeading) {
                    AsyncImage(url: URL(string: current.background ?? current.poster ?? "")) { image in
                        image
                            .resizable()
                            .scaledToFill()
                    } placeholder: {
                        Color.white.opacity(0.08)
                    }
                    .frame(height: 260)
                    .clipped()
                    .overlay(
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.85), .black],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    HStack(alignment: .bottom, spacing: 16) {
                        AsyncImage(url: URL(string: current.poster ?? "")) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.1))
                        }
                        .frame(width: 110, height: 165)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .shadow(radius: 10)

                        VStack(alignment: .leading, spacing: 8) {
                            Text(current.name)
                                .font(.title2.bold())
                                .foregroundStyle(.white)
                                .lineLimit(2)

                            HStack(spacing: 8) {
                                if let rating = current.imdbRating, !rating.isEmpty {
                                    BadgeView(text: "IMDb \(rating)", icon: "star.fill", color: .yellow)
                                }
                                if let year = current.releaseInfo, !year.isEmpty {
                                    BadgeView(text: year, icon: nil, color: .white.opacity(0.2))
                                }
                                if let runtime = current.runtime, !runtime.isEmpty {
                                    BadgeView(text: runtime, icon: "clock", color: .white.opacity(0.2))
                                }
                            }
                        }
                    }
                    .padding()
                }

                VStack(alignment: .leading, spacing: 16) {
                    if let genres = current.genres, !genres.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(genres, id: \.self) { genre in
                                    Text(genre)
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Color.white.opacity(0.12))
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }

                    // Directe Afspeelknop met standaardspeler uit Settings
                    Button {
                        let demoStream = "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4"
                        PlayerRouter.play(
                            urlString: demoStream,
                            title: current.name,
                            engine: selectedPlayer,
                            openURL: openURL,
                            onOpenInternal: { url in
                                activeStreamURL = url
                                showPlayer = true
                            },
                            onExternalUnavailable: { message in
                                alertMessage = message
                                showInfoAlert = true
                            }
                        )
                    } label: {
                        HStack {
                            Image(systemName: "play.fill")
                            Text("Afspelen")
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    #if os(tvOS)
                    .buttonStyle(.card)
                    #else
                    .buttonStyle(.plain)
                    #endif

                    Text("Standaardspeler: \(selectedPlayer.rawValue) (aan te passen in Settings)")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if let description = current.description, !description.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("VERHAAL")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(description)
                                .font(.body)
                                .foregroundStyle(.white.opacity(0.9))
                                .lineSpacing(4)
                        }
                    }
                }
                .padding(.horizontal)
            }
            .padding(.bottom, 32)
        }
        .background(Color.black.ignoresSafeArea())
        .navigationTitle(current.name)
        #if !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task {
            if let fetched = await cinemeta.fetchDetail(type: item.type, id: item.id) {
                detailedItem = fetched
            }
        }
        .fullScreenCover(isPresented: $showPlayer) {
            if let url = activeStreamURL {
                AetherEnginePlayerView(
                    url: url,
                    title: current.name
                )
            }
        }
        .alert("Externe speler niet geopend", isPresented: $showInfoAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
    }
}

struct BadgeView: View {
    let text: String
    let icon: String?
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(.caption2)
            }
            Text(text)
                .font(.caption2.weight(.bold))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color == .yellow ? color.opacity(0.2) : color)
        .foregroundStyle(color == .yellow ? .yellow : .white)
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

import SwiftUI

struct MediaDetailView: View {
    let item: MediaItem
    @ObservedObject var cinemeta: CinemetaService
    @EnvironmentObject var hubStore: MediaHubStore
    @Environment(\.openURL) var openURL
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("defaultVideoPlayer") private var defaultPlayerRaw: String = VideoPlayerType.aetherEngine.rawValue
    @AppStorage("subtitlesLanguage") private var subtitlesLanguage: String = "Off"
    @AppStorage("useOpenSubtitlesAddon") private var useOpenSubtitlesAddon: Bool = true

    @State private var detailedItem: MediaItem?
    @State private var subtitles: [SubtitleTrack] = []
    @State private var activeStreamURL: URL?
    @State private var showPlayer = false
    @State private var showInfoAlert = false
    @State private var alertMessage = ""

    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }
    private var current: MediaItem { detailedItem ?? item }
    private var selectedPlayer: VideoPlayerType {
        VideoPlayerType(rawValue: defaultPlayerRaw) ?? .aetherEngine
    }

    private let demoSources: [(quality: String, title: String, size: String, url: String)] = [
        ("4K", "Demo Stream · 2160p HDR", "4.2 GB", "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4"),
        ("1080p", "Demo Stream · 1080p WEB-DL", "1.8 GB", "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4"),
        ("720p", "Demo Stream · 720p", "0.9 GB", "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/Sintel.mp4")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Hero Backdrop + Poster Header
                GeometryReader { geo in
                    ZStack(alignment: .bottomLeading) {
                        AsyncImage(url: URL(string: current.background ?? current.poster ?? "")) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            theme.cardBackground
                        }
                        .frame(width: geo.size.width, height: 260)
                        .clipped()
                        .overlay(
                            LinearGradient(
                                colors: [.clear, theme.background.opacity(0.85), theme.background],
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
                            .frame(width: 105, height: 158)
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
                        .frame(width: geo.size.width, alignment: .leading)
                    }
                    .frame(width: geo.size.width, height: 260)
                    .clipped()
                }
                .frame(height: 260)

                VStack(alignment: .leading, spacing: 18) {
                    if let genres = current.genres, !genres.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(genres, id: \.self) { genre in
                                    Text(genre)
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(theme.cardBackground)
                                        .foregroundStyle(.white.opacity(0.9))
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }

                    // Knoppenbalk: Afspelen + My List
                    HStack(spacing: 12) {
                        Button {
                            playStream(urlString: demoSources[0].url)
                        } label: {
                            HStack {
                                Image(systemName: "play.fill")
                                Text("Afspelen")
                                    .font(.headline)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(theme.accent)
                            .foregroundStyle(.black)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        #if os(tvOS)
                        .buttonStyle(.card)
                        #else
                        .buttonStyle(.plain)
                        #endif

                        Button {
                            hubStore.toggleMyList(current)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: hubStore.isInMyList(current) ? "checkmark" : "plus")
                                Text(hubStore.isInMyList(current) ? "Opgeslagen" : "My List")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 14)
                            .background(theme.cardBackground)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        #if os(tvOS)
                        .buttonStyle(.card)
                        #else
                        .buttonStyle(.plain)
                        #endif
                    }

                    Text("Standaardspeler: \(selectedPlayer.rawValue) (aan te passen in Settings)")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if let description = current.description, !description.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            MHSectionHeader(title: "Verhaal")
                            Text(description)
                                .font(.body)
                                .foregroundStyle(.white.opacity(0.9))
                                .lineSpacing(4)
                        }
                    }

                    // Sources-lijst met kwaliteitsbadges
                    VStack(alignment: .leading, spacing: 10) {
                        MHSectionHeader(title: "Sources")

                        ForEach(demoSources, id: \.url) { source in
                            Button {
                                playStream(urlString: source.url)
                            } label: {
                                HStack(spacing: 12) {
                                    Text(source.quality)
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(theme.accent.opacity(0.2))
                                        .foregroundStyle(theme.accent)
                                        .clipShape(RoundedRectangle(cornerRadius: 6))

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(source.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.white)
                                        Text(source.size)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    Image(systemName: "play.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(theme.accent)
                                }
                                .padding(14)
                                .background(theme.cardBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // OpenSubtitles-resultaten
                    if useOpenSubtitlesAddon && !subtitles.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            MHSectionHeader(title: "Subtitles (OpenSubtitles v3)")
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(subtitles.prefix(6)) { sub in
                                        Text(sub.lang.uppercased())
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(theme.cardBackground)
                                            .foregroundStyle(theme.accent)
                                            .clipShape(Capsule())
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal)
            }
            .padding(.bottom, 32)
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle(current.name)
        #if !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task {
            if let fetched = await cinemeta.fetchDetail(type: item.type, id: item.id) {
                detailedItem = fetched
            }
            if useOpenSubtitlesAddon {
                subtitles = await OpenSubtitlesService.fetchSubtitles(
                    type: item.type,
                    imdbId: item.id,
                    preferredLanguage: subtitlesLanguage
                )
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

    private func playStream(urlString: String) {
        hubStore.markAsWatched(current)
        PlayerRouter.play(
            urlString: urlString,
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

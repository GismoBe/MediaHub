import SwiftUI

struct MediaDetailView: View {
    let item: MediaItem
    @ObservedObject var cinemeta: CinemetaService
    @EnvironmentObject var hubStore: MediaHubStore
    @EnvironmentObject var sourcesStore: StreamingSourcesStore
    @Environment(\.openURL) var openURL
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("defaultVideoPlayer") private var defaultPlayerRaw: String = VideoPlayerType.aetherEngine.rawValue
    @AppStorage("subtitlesLanguage") private var subtitlesLanguage: String = "Off"
    @AppStorage("useOpenSubtitlesAddon") private var useOpenSubtitlesAddon: Bool = true

    @State private var detailedItem: MediaItem?
    @State private var subtitles: [SubtitleTrack] = []
    @State private var fetchedStreams: [FetchedStream] = []
    @State private var isLoadingStreams = false
    @State private var selectedSeason: Int = 1
    @State private var selectedEpisode: Int = 1
    @State private var activeStreamURL: URL?
    @State private var activeStreamTitle: String = ""
    @State private var showPlayer = false
    @State private var showInfoAlert = false
    @State private var alertMessage = ""

    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }
    private var current: MediaItem { detailedItem ?? item }
    private var selectedPlayer: VideoPlayerType {
        VideoPlayerType(rawValue: defaultPlayerRaw) ?? .aetherEngine
    }

    private var allRegularEpisodes: [CinemetaEpisode] {
        (current.videos ?? []).filter { ($0.season ?? 0) > 0 }
    }

    private var watchedTotal: Int {
        hubStore.watchedCount(for: current.id, in: allRegularEpisodes)
    }

    private var availableSeasons: [Int] {
        let seasons = allRegularEpisodes.compactMap { $0.season }
        return Array(Set(seasons)).sorted()
    }

    private var episodesForSelectedSeason: [CinemetaEpisode] {
        allRegularEpisodes
            .filter { $0.season == selectedSeason }
            .sorted { ($0.episode ?? 0) < ($1.episode ?? 0) }
    }

    private var similarItems: [MediaItem] {
        let pool = current.type == "series" ? cinemeta.series : cinemeta.movies
        return Array(pool.filter { $0.id != current.id }.prefix(8))
    }

    private var trailerURL: URL? {
        if let source = current.trailers?.first?.source, !source.isEmpty {
            return URL(string: "https://www.youtube.com/watch?v=\(source)")
        }
        return nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                GeometryReader { geo in
                    ZStack(alignment: .bottomLeading) {
                        AsyncImage(url: URL(string: current.background ?? current.poster ?? "")) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            theme.cardBackground
                        }
                        .frame(width: geo.size.width, height: 300)
                        .clipped()
                        .overlay(
                            LinearGradient(
                                colors: [.clear, theme.background.opacity(0.75), theme.background],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                        VStack(alignment: .leading, spacing: 6) {
                            Text(current.name)
                                .font(.largeTitle.bold())
                                .foregroundStyle(.white)
                                .lineLimit(2)

                            HStack(spacing: 8) {
                                if let rating = current.imdbRating, !rating.isEmpty {
                                    Label(rating, systemImage: "star.fill")
                                        .font(.caption.bold())
                                        .foregroundStyle(.yellow)
                                }
                                if let year = current.releaseInfo, !year.isEmpty {
                                    Text("· \(year)")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.white.opacity(0.85))
                                }
                                if let runtime = current.runtime, !runtime.isEmpty {
                                    Text("· \(runtime)")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.white.opacity(0.85))
                                }
                                if let genres = current.genres, !genres.isEmpty {
                                    Text("· \(genres.prefix(2).joined(separator: ", "))")
                                        .font(.caption)
                                        .foregroundStyle(.white.opacity(0.8))
                                        .lineLimit(1)
                                }

                                Spacer(minLength: 4)

                                if trailerURL != nil {
                                    HStack(spacing: 3) {
                                        Image(systemName: "film")
                                            .font(.system(size: 9))
                                        Text("TRAILER")
                                            .font(.system(size: 9, weight: .bold))
                                    }
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(theme.accent)
                                    .foregroundStyle(.black)
                                    .clipShape(Capsule())
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 10)
                        .frame(width: geo.size.width, alignment: .leading)
                    }
                    .frame(width: geo.size.width, height: 300)
                    .clipped()
                }
                .frame(height: 300)

                VStack(alignment: .leading, spacing: 18) {
                    // Knoppenbalk: Play | + My List | Trailer
                    HStack(spacing: 10) {
                        Button {
                            if let best = fetchedStreams.first {
                                let playTitle = current.type == "series"
                                    ? "\(current.name) · S\(selectedSeason)E\(selectedEpisode)"
                                    : current.name
                                playStream(urlString: best.url, title: playTitle)
                            }
                        } label: {
                            Label(fetchedStreams.first.map { "Play \($0.quality)" } ?? "Play", systemImage: "play")
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(fetchedStreams.isEmpty ? Color.white.opacity(0.15) : theme.accent)
                                .foregroundStyle(fetchedStreams.isEmpty ? .white.opacity(0.6) : .black)
                                .clipShape(Capsule())
                        }
                        .disabled(fetchedStreams.isEmpty)
                        #if os(tvOS)
                        .buttonStyle(.card)
                        #else
                        .buttonStyle(.plain)
                        #endif

                        Button {
                            hubStore.toggleMyList(current)
                        } label: {
                            Label(
                                hubStore.isInMyList(current) ? "Saved" : "My List",
                                systemImage: hubStore.isInMyList(current) ? "checkmark" : "plus"
                            )
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(theme.cardBackground)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                        }
                        #if os(tvOS)
                        .buttonStyle(.card)
                        #else
                        .buttonStyle(.plain)
                        #endif

                        if let tURL = trailerURL {
                            Button {
                                openURL(tURL)
                            } label: {
                                Label("Trailer", systemImage: "film")
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 12)
                                    .background(theme.cardBackground)
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                            }
                            #if os(tvOS)
                            .buttonStyle(.card)
                            #else
                            .buttonStyle(.plain)
                            #endif
                        }
                    }

                    if let description = current.description, !description.isEmpty {
                        Text(description)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.9))
                            .lineSpacing(4)
                    }

                    // Voortgangsbalk + Seizoenen & Afleveringen (series)
                    if !availableSeasons.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            // Voortgangsbalk: "Heb X/Y afleveringen bekeken"
                            let total = max(allRegularEpisodes.count, 1)
                            let progress = Double(watchedTotal) / Double(total)

                            HStack(spacing: 10) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(watchedTotal > 0 ? Color.green : .secondary)
                                Text("Heb \(watchedTotal)/\(allRegularEpisodes.count) afleveringen bekeken")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                                Spacer()
                                Text("\(Int(progress * 100))%")
                                    .font(.caption2.bold())
                                    .foregroundStyle(theme.accent)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(theme.cardBackground)
                            .clipShape(Capsule())
                            .overlay(
                                GeometryReader { barGeo in
                                    Capsule()
                                        .fill(theme.accent.opacity(0.18))
                                        .frame(width: barGeo.size.width * CGFloat(min(max(progress, 0), 1)))
                                }
                                .allowsHitTesting(false)
                            )

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 10) {
                                    ForEach(availableSeasons, id: \.self) { season in
                                        Button {
                                            selectedSeason = season
                                            selectedEpisode = 1
                                            Task { await loadStreams() }
                                        } label: {
                                            Text("Season \(season)")
                                                .font(.caption.weight(.semibold))
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 8)
                                                .background(selectedSeason == season ? theme.accent : theme.cardBackground)
                                                .foregroundStyle(selectedSeason == season ? .black : .white)
                                                .clipShape(Capsule())
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 14) {
                                    ForEach(episodesForSelectedSeason) { ep in
                                        let epNum = ep.episode ?? 1
                                        let watched = hubStore.isEpisodeWatched(
                                            seriesId: current.id,
                                            season: selectedSeason,
                                            episode: epNum
                                        )
                                        Button {
                                            selectedEpisode = epNum
                                            Task { await loadStreams() }
                                        } label: {
                                            EpisodeCardView(
                                                episode: ep,
                                                theme: theme,
                                                isSelected: selectedEpisode == epNum,
                                                isWatched: watched,
                                                onToggleWatched: {
                                                    hubStore.toggleEpisodeWatched(
                                                        seriesId: current.id,
                                                        season: selectedSeason,
                                                        episode: epNum
                                                    )
                                                }
                                            )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }

                    // Echte Sources-lijst via StreamFetcherService
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(current.type == "series" ? "Sources · S\(selectedSeason)E\(selectedEpisode)" : "Sources")
                                .font(.headline.bold())
                                .foregroundStyle(.white)
                            Spacer()
                            if isLoadingStreams {
                                ProgressView()
                                    .tint(theme.accent)
                            }
                        }

                        if isLoadingStreams && fetchedStreams.isEmpty {
                            Text("Streams ophalen uit je addons...")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding()
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(theme.cardBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                        } else if fetchedStreams.isEmpty {
                            Text("Geen streams gevonden. Controleer of je in Settings → Streaming sources een Debrid API-key (zoals TorBox of Real-Debrid) hebt ingevuld of een eigen Stremio-addon hebt toegevoegd.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding()
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(theme.cardBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                        } else {
                            ForEach(fetchedStreams) { source in
                                Button {
                                    let playTitle = current.type == "series"
                                        ? "\(current.name) · S\(selectedSeason)E\(selectedEpisode)"
                                        : current.name
                                    playStream(urlString: source.url, title: playTitle)
                                } label: {
                                    HStack(spacing: 12) {
                                        VStack(alignment: .leading, spacing: 5) {
                                            HStack(spacing: 8) {
                                                Text(source.quality)
                                                    .font(.headline.bold())
                                                    .foregroundStyle(.white)

                                                Text(source.badge)
                                                    .font(.caption2.bold())
                                                    .padding(.horizontal, 8)
                                                    .padding(.vertical, 3)
                                                    .background(source.isBest ? theme.accent : Color.white.opacity(0.12))
                                                    .foregroundStyle(source.isBest ? .black : .white.opacity(0.85))
                                                    .clipShape(Capsule())
                                            }

                                            Text(source.filename)
                                                .font(.caption)
                                                .foregroundStyle(.white.opacity(0.85))
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)

                                            Text(source.provider)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }

                                        Spacer()

                                        Image(systemName: "play")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(theme.accent)
                                    }
                                    .padding(14)
                                    .background(theme.cardBackground)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16)
                                            .stroke(source.isBest ? theme.accent : Color.white.opacity(0.08), lineWidth: source.isBest ? 1.5 : 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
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

                    // Cast-rij
                    if let cast = current.cast, !cast.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            MHSectionHeader(title: "Cast")
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 14) {
                                    ForEach(cast.prefix(12), id: \.self) { actor in
                                        VStack(spacing: 6) {
                                            Circle()
                                                .fill(theme.cardBackground)
                                                .frame(width: 60, height: 60)
                                                .overlay(
                                                    Text(initials(for: actor))
                                                        .font(.headline)
                                                        .foregroundStyle(theme.accent)
                                                )
                                            Text(actor)
                                                .font(.caption2.weight(.medium))
                                                .foregroundStyle(.white)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.center)
                                                .frame(width: 68)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // More like this
                    if !similarItems.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            MHSectionHeader(title: "More like this")
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(similarItems) { sim in
                                        NavigationLink {
                                            MediaDetailView(item: sim, cinemeta: cinemeta)
                                        } label: {
                                            PosterCard(item: sim)
                                        }
                                        .buttonStyle(.plain)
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
                if let firstSeason = availableSeasons.first {
                    selectedSeason = firstSeason
                }
            }
            await loadStreams()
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
                    title: activeStreamTitle
                )
            }
        }
        .alert("Externe speler niet geopend", isPresented: $showInfoAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
    }

    private func loadStreams() async {
        isLoadingStreams = true
        defer { isLoadingStreams = false }
        fetchedStreams = await StreamFetcherService.fetchStreams(
            type: current.type,
            imdbId: current.id,
            season: current.type == "series" ? selectedSeason : nil,
            episode: current.type == "series" ? selectedEpisode : nil,
            store: sourcesStore
        )
    }

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }.map { String($0).uppercased() }
        return letters.joined()
    }

    private func playStream(urlString: String, title: String) {
        hubStore.markAsWatched(current)
        if current.type == "series" {
            hubStore.markEpisodeWatched(
                seriesId: current.id,
                season: selectedSeason,
                episode: selectedEpisode
            )
        }
        activeStreamTitle = title
        PlayerRouter.play(
            urlString: urlString,
            title: title,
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

struct EpisodeCardView: View {
    let episode: CinemetaEpisode
    let theme: AppTheme
    var isSelected: Bool = false
    var isWatched: Bool = false
    var onToggleWatched: (() -> Void)? = nil

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImage(url: URL(string: episode.thumbnail ?? "")) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                theme.cardBackground
            }
            .frame(width: 260, height: 150)
            .clipped()
            .overlay(
                LinearGradient(
                    colors: [.clear, .black.opacity(0.85)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            // Groen vinkje rechtsboven (tik om aan/uit te zetten)
            if let onToggle = onToggleWatched {
                VStack {
                    HStack {
                        Spacer()
                        Button(action: onToggle) {
                            Image(systemName: isWatched ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(isWatched ? Color.green : Color.white.opacity(0.75))
                                .padding(6)
                                .background(Color.black.opacity(0.45))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .padding(8)
                    }
                    Spacer()
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("AFLEVERING \(episode.episode ?? 1)")
                    .font(.caption2.bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(isSelected ? theme.accent : Color.white.opacity(0.2))
                    .foregroundStyle(isSelected ? .black : .white)
                    .clipShape(Capsule())

                Text(episode.displayTitle)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .lineLimit(1)

                if let overview = episode.overview, !overview.isEmpty {
                    Text(overview)
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(2)
                }

                if let date = episode.formattedDate {
                    Text(date)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(0.65))
                }
            }
            .padding(12)
        }
        .frame(width: 260, height: 150)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isSelected ? theme.accent : Color.white.opacity(0.15), lineWidth: isSelected ? 2 : 1)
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

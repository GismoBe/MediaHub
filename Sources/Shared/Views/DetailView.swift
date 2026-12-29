import SwiftUI

struct MediaDetailView: View {
    let item: MediaItem
    @ObservedObject var cinemeta: CinemetaService
    @EnvironmentObject var hubStore: MediaHubStore
    @EnvironmentObject var sourcesStore: StreamingSourcesStore
    @StateObject private var downloadManager = DownloadManager.shared
    @Environment(\.openURL) var openURL
    @State private var showTrailerHelp = false
    @State private var activeQuality = ""
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("defaultVideoPlayer") private var defaultPlayerRaw: String = VideoPlayerType.aetherEngine.rawValue
    @AppStorage("subtitlesLanguage") private var subtitlesLanguage: String = "Off"
    @AppStorage("useOpenSubtitlesAddon") private var useOpenSubtitlesAddon: Bool = true
    @AppStorage("alwaysUseVLC") private var alwaysUseVLC: Bool = false
    @State private var detailedItem: MediaItem?
    @State private var tmdbCast: [TMDBCastMember] = []
    @State private var subtitles: [SubtitleTrack] = []
    @State private var selectedSubtitleURL: URL?
    @State private var fetchedStreams: [FetchedStream] = []
    @State private var isLoadingStreams = false
    @State private var selectedSeason: Int = 1
    @State private var selectedEpisode: Int = 1
    @State private var activeStreamURL: URL?
    @State private var activeStreamTitle: String = ""
    @State private var showPlayer = false
    @State private var showInfoAlert = false
    @State private var alertMessage = ""

    private let bgColor = Color(hex: "#0B1017")
    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }
    private var current: MediaItem { detailedItem ?? item }
    private var selectedPlayer: VideoPlayerType {
        VideoPlayerType(rawValue: defaultPlayerRaw) ?? .aetherEngine
    }

    private var heroHeight: CGFloat {
        #if os(tvOS)
        700
        #else
        300
        #endif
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

    private var titleSize: CGFloat {
        #if os(tvOS)
        64
        #else
        30
        #endif
    }

    var body: some View {
        detailContent
            .alert("Trailer kan niet openen", isPresented: $showTrailerHelp) {
                Button(tr("OK"), role: .cancel) {}
            } message: {
                Text(tr("Installeer de YouTube-app op je Apple TV."))
            }
    }

    private var detailContent: some View {
        ZStack {
            MHBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    ZStack(alignment: .bottomLeading) {
                        AsyncImage(url: URL(string: current.background ?? current.poster ?? "")) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Color(hex: "#111820")
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: heroHeight)
                        .clipped()
                        .overlay(LinearGradient(colors: [.black.opacity(0.8), .black.opacity(0.45), .clear],
                                            startPoint: .leading, endPoint: .trailing))
            .mask(LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom))

                        VStack(alignment: .leading, spacing: 10) {
                            Text(current.name.uppercased())
                                .font(.system(size: titleSize, weight: .heavy))
                                .foregroundStyle(.white)
                                .lineLimit(2)

                            HStack(spacing: 10) {
                                if let rating = current.imdbRating, !rating.isEmpty {
                                    Label(rating, systemImage: "star.fill")
                                        .font(.subheadline.bold())
                                        .foregroundStyle(.yellow)
                                }
                                if let year = current.releaseInfo, !year.isEmpty {
                                    Text("· \(year)")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.white.opacity(0.85))
                                }
                                if let runtime = current.runtime, !runtime.isEmpty {
                                    Text("· \(runtime)")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.white.opacity(0.85))
                                }
                                if let genres = current.genres, !genres.isEmpty {
                                    Text("· \(genres.prefix(3).joined(separator: ", "))")
                                        .font(.subheadline)
                                        .foregroundStyle(.white.opacity(0.75))
                                        .lineLimit(1)
                                }
                            }

                            if let description = current.description, !description.isEmpty {
                                Text(description)
                                    .font(.subheadline)
                                    .foregroundStyle(.white.opacity(0.82))
                                    .lineLimit(3)
                                    .frame(maxWidth: 780, alignment: .leading)
                            }

                            QualityBadges(names: fetchedStreams.map(\.filename),
                                          has4K: fetchedStreams.contains { $0.quality == "4K" })

                            HStack(spacing: 14) {
                                Button {
                                    if let best = fetchedStreams.first {
                                        let playTitle = current.type == "series"
                                            ? "\(current.name) · S\(selectedSeason)E\(selectedEpisode)"
                                            : current.name
                                        playStream(urlString: best.url, title: playTitle)
                                    }
                                } label: {
                                    MHPillLabel(
                                        title: fetchedStreams.first.map { "\(tr("Play")) \($0.quality)" } ?? tr("Play"),
                                        icon: "play.fill",
                                        isPrimary: !fetchedStreams.isEmpty,
                                        accent: theme.accent
                                    )
                                }
                                .disabled(fetchedStreams.isEmpty)
                                .buttonStyle(MHFlatButtonStyle())

                                Button {
                                    hubStore.toggleMyList(current)
                                } label: {
                                    MHPillLabel(
                                        title: hubStore.isInMyList(current) ? "In My List" : "My List",
                                        icon: hubStore.isInMyList(current) ? "checkmark" : "plus",
                                        isPrimary: false,
                                        accent: theme.accent
                                    )
                                }
                                .buttonStyle(MHFlatButtonStyle())

                                Button {
                                    if current.type == "series" {
                                        hubStore.toggleEpisodeWatched(
                                            seriesId: current.id,
                                            season: selectedSeason,
                                            episode: selectedEpisode
                                        )
                                    } else {
                                        hubStore.markAsWatched(current)
                                    }
                                } label: {
                                    let isEpWatched = current.type == "series"
                                        ? hubStore.isEpisodeWatched(seriesId: current.id, season: selectedSeason, episode: selectedEpisode)
                                        : false
                                    MHPillLabel(
                                        title: isEpWatched ? "Watched" : "Mark as watched",
                                        icon: isEpWatched ? "checkmark.circle.fill" : "checkmark.circle",
                                        isPrimary: false,
                                        accent: theme.accent
                                    )
                                }
                                .buttonStyle(MHFlatButtonStyle())

                                if let tURL = trailerURL {
                                    Button {
                                        // Apple TV heeft geen browser: open de YouTube-app
                                        let link = tURL.absoluteString.replacingOccurrences(of: "https://", with: "youtube://")
                                        openURL(URL(string: link) ?? tURL) { opened in
                                            if !opened { showTrailerHelp = true }
                                        }
                                    } label: {
                                        MHPillLabel(title: "Trailer", icon: "film", isPrimary: false, accent: theme.accent)
                                    }
                                    .buttonStyle(MHFlatButtonStyle())
                                }
                            }
                            .padding(.top, 6)
                        }
                        .padding(.horizontal, 40)
                        .padding(.bottom, 28)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: heroHeight)
                    .clipped()

                    VStack(alignment: .leading, spacing: 30) {
                        if !availableSeasons.isEmpty {
                            VStack(alignment: .leading, spacing: 14) {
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
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Color.white.opacity(0.06))
                                .clipShape(Capsule())

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 12) {
                                        ForEach(availableSeasons, id: \.self) { season in
                                            MHChipButton(
                                                title: "Season \(season)",
                                                isSelected: selectedSeason == season,
                                                accent: theme.accent
                                            ) {
                                                selectedSeason = season
                                                selectedEpisode = 1
                                                Task { await loadStreams() }
                                            }
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 18) {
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
                                            .buttonStyle(MHFlatButtonStyle())
                                        }
                                    }
                                    .padding(.vertical, 20)
                                    .padding(.horizontal, 20)
                                }
                                .scrollClipDisabled()
                            }
                        }

                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 10) {
                                Text(current.type == "series" ? "STREAMS · S\(selectedSeason)E\(selectedEpisode)" : "STREAMS")
                                    .font(.title3.weight(.heavy))
                                    .tracking(0.8)
                                    .foregroundStyle(.white)
                                if isLoadingStreams {
                                    ProgressView()
                                        .tint(theme.accent)
                                }
                            }

                            if isLoadingStreams && fetchedStreams.isEmpty {
                                Text(tr("Streams ophalen uit je addons..."))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .padding(18)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color.white.opacity(0.06))
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                            } else if fetchedStreams.isEmpty {
                                Text(tr("Geen streams gevonden. Controleer of je in Settings → Streaming sources een Debrid API-key hebt ingevuld of een eigen Stremio-addon hebt toegevoegd."))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .padding(18)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color.white.opacity(0.06))
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                            } else {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 18) {
                                        ForEach(fetchedStreams) { source in
                                            MHStreamCard(
                                                source: source,
                                                theme: theme,
                                                onPlay: {
                                                    let playTitle = current.type == "series"
                                                        ? "\(current.name) · S\(selectedSeason)E\(selectedEpisode)"
                                                        : current.name
                                                    playStream(urlString: source.url, title: playTitle)
                                                }
                                            )
                                        }
                                    }
                                    .padding(.horizontal, 24)
                                    .padding(.vertical, 18)
                                }
                                .scrollClipDisabled()
                                    .padding(.vertical, 12)
                            }
                        }

                        if useOpenSubtitlesAddon && !subtitles.isEmpty {
                            let visibleSubs = Array(subtitles.prefix(8))
                            VStack(alignment: .leading, spacing: 12) {
                                Text(tr("SUBTITLES (OPENSUBTITLES V3)"))
                                    .font(.caption.weight(.heavy))
                                    .tracking(0.8)
                                    .foregroundStyle(.white.opacity(0.75))

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 10) {
                                        ForEach(Array(visibleSubs.enumerated()), id: \.element.id) { index, sub in
                                            let isSelected = selectedSubtitleURL?.absoluteString == sub.url
                                            let langUpper = sub.lang.uppercased()
                                            let countUpToNow = visibleSubs[0...index]
                                                .filter { $0.lang.uppercased() == langUpper }
                                                .count
                                            let labelText = visibleSubs.filter({ $0.lang.uppercased() == langUpper }).count > 1
                                                ? "\(langUpper) \(countUpToNow)"
                                                : langUpper

                                            MHChipButton(
                                                title: labelText,
                                                isSelected: isSelected,
                                                accent: theme.accent
                                            ) {
                                                selectedSubtitleURL = URL(string: sub.url)
                                            }
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }

                        if !tmdbCast.isEmpty {
                            VStack(alignment: .leading, spacing: 14) {
                                Text(tr("CAST"))
                                    .font(.title3.weight(.heavy))
                                    .tracking(0.8)
                                    .foregroundStyle(.white)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 22) {
                                        ForEach(tmdbCast) { actor in
                                            VStack(spacing: 8) {
                                                AsyncImage(url: actor.profileURL) { image in
                                                    image.resizable().scaledToFill()
                                                } placeholder: {
                                                    Circle()
                                                        .fill(Color.white.opacity(0.08))
                                                        .overlay(
                                                            Text(initials(for: actor.name))
                                                                .font(.title3)
                                                                .foregroundStyle(theme.accent)
                                                        )
                                                }
                                                .frame(width: castAvatarSize, height: castAvatarSize)
                                                .clipShape(Circle())

                                                Text(actor.name)
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundStyle(.white)
                                                    .lineLimit(1)
                                                    .frame(width: castWidth)

                                                if !actor.character.isEmpty {
                                                    Text(actor.character)
                                                        .font(.caption2)
                                                        .foregroundStyle(.secondary)
                                                        .lineLimit(1)
                                                        .frame(width: castWidth)
                                                }
                                            }
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }

                        if !similarItems.isEmpty {
                            VStack(alignment: .leading, spacing: 14) {
                                Text(tr("MORE LIKE THIS"))
                                    .font(.title3.weight(.heavy))
                                    .tracking(0.8)
                                    .foregroundStyle(.white)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 24) {
                                        ForEach(similarItems) { sim in
                                            MHPosterLink(item: sim, cinemeta: cinemeta)
                                        }
                                    }
                                    .padding(.vertical, 16)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 40)
                }
                .padding(.bottom, 48)
            }
        }
        #if !os(tvOS)
        .navigationTitle(current.name)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task {
            if let fetched = await cinemeta.fetchDetail(type: item.type, id: item.id) {
                detailedItem = fetched
                if let firstSeason = availableSeasons.first {
                    selectedSeason = firstSeason
                }
            }
            async let castLoad = TMDBService.fetchCast(imdbId: item.id, type: item.type)
            async let streamsLoad: Void = loadStreams()
            if useOpenSubtitlesAddon {
                subtitles = await OpenSubtitlesService.fetchSubtitles(
                    type: item.type,
                    imdbId: item.id,
                    preferredLanguage: subtitlesLanguage
                )
                // Alleen automatisch kiezen als de taal klopt met je instelling
                if let code = OpenSubtitlesService.languageCode(for: subtitlesLanguage),
                   let firstSub = subtitles.first(where: { $0.lang == code }) {
                    selectedSubtitleURL = URL(string: firstSub.url)
                }
            }
            tmdbCast = await castLoad
            _ = await streamsLoad
        }
        .fullScreenCover(isPresented: $showPlayer) {
            if let url = activeStreamURL {
                AetherEnginePlayerView(
                    url: url,
                    title: activeStreamTitle,
                    subtitleURL: selectedSubtitleURL,
                    subtitles: subtitles,
                    quality: activeQuality
                )
            }
        }
        .alert("Externe speler niet geopend", isPresented: $showInfoAlert) {
            Button(tr("OK"), role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
    }

    private var castAvatarSize: CGFloat {
        #if os(tvOS)
        88
        #else
        64
        #endif
    }

    private var castWidth: CGFloat {
        #if os(tvOS)
        118
        #else
        76
        #endif
    }

    private func loadStreams() async {
        isLoadingStreams = true
        defer { isLoadingStreams = false }
        fetchedStreams = await StreamFetcherService.fetchStreams(
            type: current.type,
            imdbId: current.id,
            title: current.name,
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
        let finalURLString = downloadManager.localFileURL(for: urlString)?.absoluteString ?? urlString
        activeStreamTitle = title
        activeQuality = fetchedStreams.first { $0.url == urlString }?.quality ?? ""
        PlayerRouter.play(
            urlString: finalURLString,
            title: title,
            engine: alwaysUseVLC ? .vlc : selectedPlayer,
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

struct MHChipButton: View {
    let title: String
    let isSelected: Bool
    let accent: Color
    let action: () -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if isSelected { Image(systemName: "checkmark") }
                Text(tr(title))
            }
                .font(.subheadline.weight(isSelected ? .bold : .semibold))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(isFocused ? Color.white : (isSelected ? accent : Color.white.opacity(0.14)))
                .foregroundStyle(isFocused || isSelected ? .black : .white)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(isFocused ? Color.white : Color.clear, lineWidth: 2)
                )
                .scaleEffect(isFocused ? 1.04 : 1.0)
                .animation(.easeOut(duration: 0.14), value: isFocused)
        }
        .buttonStyle(MHFlatButtonStyle())
        .focused($isFocused)
    }
}

private struct MHStreamCard: View {
    let source: FetchedStream
    let theme: AppTheme
    let onPlay: () -> Void
    @FocusState private var isFocused: Bool

    private var cardSize: CGSize {
        #if os(tvOS)
        CGSize(width: 470, height: 230)
        #else
        CGSize(width: 310, height: 150)
        #endif
    }

    var body: some View {
        Button(action: onPlay) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(source.quality)
                        .font(.title3.bold())
                        .fixedSize()
                        .foregroundStyle(.white)

                    if let fileSize = source.fileSize, !fileSize.isEmpty {
                        Text(fileSize)
                            .font(.caption.weight(.semibold))
                            .fixedSize()
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.12))
                            .foregroundStyle(.white.opacity(0.9))
                            .clipShape(Capsule())
                    }

                    Spacer()

                    if source.isBest {
                        Text(tr("BEST"))
                            .font(.caption2.bold())
                            .fixedSize()
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(theme.accent)
                            .foregroundStyle(.black)
                            .clipShape(Capsule())
                    }
                }

                Text(source.filename)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 4)

                HStack {
                    Text(source.provider)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.55))
                    Spacer()
                    Image(systemName: "play.fill")
                        .font(.caption)
                        .foregroundStyle(isFocused ? theme.accent : .white.opacity(0.6))
                }
            }
            .padding(22)
            .frame(width: cardSize.width, height: cardSize.height, alignment: .topLeading)
            .background(Color.black.opacity(isFocused ? 0.75 : 0.4))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isFocused ? Color.white : (source.isBest ? theme.accent.opacity(0.6) : Color.white.opacity(0.08)), lineWidth: isFocused ? 3 : 1)
            )
            .scaleEffect(isFocused ? 1.04 : 1.0)
            .animation(.easeOut(duration: 0.16), value: isFocused)
        }
        .buttonStyle(MHFlatButtonStyle())
        .focused($isFocused)
    }
}

struct EpisodeCardView: View {
    let episode: CinemetaEpisode
    let theme: AppTheme
    var isSelected: Bool = false
    var isWatched: Bool = false
    var onToggleWatched: (() -> Void)? = nil
    @Environment(\.isFocused) private var isFocused

    private var cardWidth: CGFloat {
        #if os(tvOS)
        560
        #else
        260
        #endif
    }

    private var cardHeight: CGFloat {
        #if os(tvOS)
        330
        #else
        150
        #endif
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImage(url: URL(string: episode.thumbnail ?? "")) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.white.opacity(0.08)
            }
            .frame(width: cardWidth, height: cardHeight)
            .clipped()
            .overlay(
                LinearGradient(
                    colors: [.clear, .black.opacity(0.85)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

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
                        .buttonStyle(MHFlatButtonStyle())
                        .padding(8)
                    }
                    Spacer()
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("AFLEVERING \(episode.episode ?? 1)")
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(isSelected ? theme.accent : Color.white.opacity(0.2))
                    .foregroundStyle(isSelected ? .black : .white)
                    .clipShape(Capsule())

                Text(episode.displayTitle)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)

                if let overview = episode.overview, !overview.isEmpty {
                    Text(overview)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                }

                if let date = episode.formattedDate {
                    Text(date)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.7))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .padding(20)
        }
        .frame(width: cardWidth, height: cardHeight)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isFocused ? Color.white : (isSelected ? theme.accent : Color.white.opacity(0.15)), lineWidth: isFocused ? 5 : (isSelected ? 2 : 1))
        )
    }
}

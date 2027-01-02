import SwiftUI

struct MediaDetailView: View {
    let item: MediaItem
    @ObservedObject var cinemeta: CinemetaService
    /// Gezet als de pagina vanuit de IPTV-tabs komt: dan alleen die bron.
    var iptvID: String? = nil
    @EnvironmentObject var hubStore: MediaHubStore
    @EnvironmentObject var sourcesStore: StreamingSourcesStore
    @StateObject private var downloadManager = DownloadManager.shared
    @Environment(\.openURL) var openURL
    @State private var showTrailerHelp = false
    @State private var tmdbTrailer = ""
    @State private var showMore = false
    @State private var cleanBackdrop: String?
    @State private var activeQuality = ""
    @State private var activeInfo = ""
    @State private var activeProgressKey = ""
    @State private var upNext: (season: Int, episode: Int, streams: [FetchedStream])?
    @State private var episodeChosen = false
    @State private var qualityFilter = ""

    private var shownStreams: [FetchedStream] {
        let list = fetchedStreams.filter { qualityFilter.isEmpty || $0.quality == qualityFilter }
        return list.isEmpty ? fetchedStreams : list
    }
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("defaultVideoPlayer") private var defaultPlayerRaw: String = VideoPlayerType.aetherEngine.rawValue
    @AppStorage("subtitlesLanguage") private var subtitlesLanguage: String = "Off"
    @AppStorage("useOpenSubtitlesAddon") private var useOpenSubtitlesAddon: Bool = true
    @AppStorage("alwaysUseVLC") private var alwaysUseVLC: Bool = false
    /// Eigen spelerkeuze voor IPTV; leeg = zoals in Instellingen.
    @AppStorage("iptv_player") private var iptvPlayer = ""
    @State private var detailedItem: MediaItem?
    @State private var tmdbCast: [TMDBCastMember] = []
    @State private var castFailed = false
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
        940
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
        let own = current.trailers?.first?.source ?? ""
        let source = own.isEmpty ? tmdbTrailer : own
        if !source.isEmpty {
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

    private var isCurrentEpisodeWatched: Bool {
        current.type == "series"
            && hubStore.isEpisodeWatched(seriesId: current.id, season: selectedSeason, episode: selectedEpisode)
    }

    // Achtergrond zonder ingebakken titel (TMDB: beelden zonder taal)
    @MainActor
    private func textlessBackdrop(id: String, isSeries: Bool) async -> String? {
        guard id.hasPrefix("tt") else { return nil }
        let base = "https://api.themoviedb.org/3/"
        let key = "api_key=\(TMDBService.apiKey)"
        let found = await MediaServerService.json("\(base)find/\(id)?external_source=imdb_id&\(key)") as? [String: Any]
        let results = found?[isSeries ? "tv_results" : "movie_results"] as? [[String: Any]]
        guard let number = results?.first?["id"] as? Int else { return nil }
        let kind = isSeries ? "tv" : "movie"
        let images = await MediaServerService.json("\(base)\(kind)/\(number)/images?include_image_language=null&\(key)") as? [String: Any]
        let backdrops = images?["backdrops"] as? [[String: Any]]
        guard let path = backdrops?.first?["file_path"] as? String else { return nil }
        return "https://image.tmdb.org/t/p/original" + path
    }

    private var titleText: some View {
        Text(current.name.uppercased())
            .font(.system(size: titleSize, weight: .heavy))
            .foregroundStyle(.white)
            .lineLimit(2)
            .frame(maxWidth: 1100, alignment: .leading)
    }

    // Titellogo via de IMDb-id; zonder logo blijft de gewone titel staan
    @ViewBuilder
    private var titleView: some View {
        if current.id.hasPrefix("tt"),
           let url = URL(string: "https://images.metahub.space/logo/medium/\(current.id)/img") {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFit()
                        .frame(maxWidth: titleSize * 10, maxHeight: titleSize * 2.5, alignment: .leading)
                } else {
                    titleText
                }
            }
        } else {
            titleText
        }
    }

    var body: some View {
        detailContent
            .alert(tr("Trailer kan niet openen"), isPresented: $showTrailerHelp) {
                Button(tr("OK"), role: .cancel) {}
            } message: {
                Text(tr("Installeer de YouTube-app op je Apple TV."))
            }
    }

    private var detailContent: some View {
        ZStack {
            MHBackground()
            MHPosterTint(url: current.poster)

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    ZStack(alignment: .bottomLeading) {
                        MHMovingBackdrop(imdbId: current.id, type: current.type,
                                         fallback: cleanBackdrop ?? current.background ?? current.poster ?? "")
                        .frame(maxWidth: .infinity)
                        .frame(height: heroHeight)
                        .clipped()
                        .overlay(LinearGradient(colors: [.black.opacity(0.8), .black.opacity(0.45), .clear],
                                            startPoint: .leading, endPoint: .trailing))
            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.55), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))

                        VStack(alignment: .leading, spacing: 16) {
                            titleView

                            DetailInfoView(item: current)
                                .task(id: current.id) {
                                    tmdbTrailer = ""
                                    tmdbTrailer = await TMDBService.fetchTrailer(imdbId: current.id, type: current.type)
                                }

                            QualityBadges(names: fetchedStreams.map(\.filename),
                                          has4K: fetchedStreams.contains { $0.quality == "4K" })

                            HStack(spacing: 14) {
                                Button {
                                    if fetchedStreams.isEmpty && iptvID != nil {
                                        Task { await playNow() }
                                    } else if let best = fetchedStreams.first {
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
                                .disabled(fetchedStreams.isEmpty && iptvID == nil)
                                .buttonStyle(MHFlatButtonStyle())

                                MHRoundButton(icon: hubStore.isInMyList(current) ? "heart.fill" : "heart") {
                                    hubStore.toggleMyList(current)
                                }

                                // Alleen zichtbaar als er echt een trailer is
                                if let tURL = trailerURL {
                                    MHRoundButton(icon: "film") {
                                        // Apple TV heeft geen browser: open de YouTube-app
                                        let link = tURL.absoluteString.replacingOccurrences(of: "https://", with: "youtube://")
                                        openURL(URL(string: link) ?? tURL) { opened in
                                            if !opened { showTrailerHelp = true }
                                        }
                                    }
                                    .accessibilityLabel("Trailer")
                                }

                                MHRoundButton(icon: "ellipsis") {
                                    showMore = true
                                }
                                .confirmationDialog(current.name, isPresented: $showMore) {
                                    Button(isCurrentEpisodeWatched ? tr("Watched") : tr("Mark as watched")) {
                                        if current.type == "series" {
                                            hubStore.toggleEpisodeWatched(
                                                seriesId: current.id,
                                                season: selectedSeason,
                                                episode: selectedEpisode
                                            )
                                            if hubStore.isEpisodeWatched(seriesId: current.id, season: selectedSeason, episode: selectedEpisode) {
                                                TrackerSync.markWatched("\(current.id):\(selectedSeason):\(selectedEpisode)")
                                            }
                                        } else {
                                            hubStore.markAsWatched(current)
                                            TrackerSync.markWatched(current.id)
                                        }
                                    }
                                }
                            }
                            .padding(.top, 6)
                        }
                        .padding(.horizontal, 40)
                        .padding(.bottom, 28)
                        #if os(tvOS)
                        .padding(.horizontal, 80)
                        #endif
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: heroHeight)
                    .clipped()
                    #if os(tvOS)
                    .padding(.horizontal, -80)
                    .padding(.top, -60)
                    #endif

                    VStack(alignment: .leading, spacing: 30) {
                        if !availableSeasons.isEmpty {
                            VStack(alignment: .leading, spacing: 14) {
                                let total = max(allRegularEpisodes.count, 1)
                                let progress = Double(watchedTotal) / Double(total)

                                HStack(spacing: 16) {
                                    Text("\(watchedTotal)/\(allRegularEpisodes.count) bekeken")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.white.opacity(0.8))
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Color.white.opacity(0.18))
                                        Capsule().fill(theme.accent)
                                            .frame(width: 420 * min(progress, 1))
                                    }
                                    .frame(width: 420, height: 6)
                                    Text("\(Int(progress * 100))%")
                                        .font(.caption2.bold())
                                        .foregroundStyle(theme.accent)
                                }

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 36) {
                                        ForEach(availableSeasons, id: \.self) { season in
                                            MHSeasonTab(
                                                title: "Seizoen \(season)",
                                                isSelected: selectedSeason == season,
                                                accent: theme.accent
                                            ) {
                                                selectedSeason = season
                                                selectedEpisode = 1
                                                episodeChosen = false
                                                fetchedStreams = []
                                            }
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(alignment: .top, spacing: 32) {
                                        ForEach(episodesForSelectedSeason) { ep in
                                            let epNum = ep.episode ?? 1
                                            let watched = hubStore.isEpisodeWatched(
                                                seriesId: current.id,
                                                season: selectedSeason,
                                                episode: epNum
                                            )
                                            Button {
                                                selectedEpisode = epNum
                                                episodeChosen = true
                                                fetchedStreams = []
                                                Task { if iptvID == nil { await loadStreams() } else { await playNow() } }
                                            } label: {
                                                EpisodeCardView(
                                                    episode: ep,
                                                    seriesName: current.name,
                                                    theme: theme,
                                                    isSelected: selectedEpisode == epNum,
                                                    isWatched: watched
                                                )
                                            }
                                            .buttonStyle(MHFlatButtonStyle())
                                            .contextMenu {
                                                Button(watched ? "Markeer als niet bekeken" : "Markeer als bekeken") {
                                                    hubStore.toggleEpisodeWatched(
                                                        seriesId: current.id,
                                                        season: selectedSeason,
                                                        episode: epNum
                                                    )
                                                }
                                            }
                                        }
                                    }
                                    .padding(.vertical, 20)
                                    .padding(.horizontal, 20)
                                }
                                .scrollClipDisabled()
                            }
                        }

                        if iptvID != nil {
                            if isLoadingStreams { ProgressView().tint(theme.accent).padding(.horizontal, 40) }
                        } else {
                            VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 10) {
                                MHSectionTitle(title: current.type == "series" && !episodeChosen ? tr("Choose an episode to see streams") : "STREAMS",
                                               detail: current.type == "series" && episodeChosen ? "S\(selectedSeason) · E\(selectedEpisode)" : "")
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
                                HStack(spacing: 14) {
                                    ForEach(["", "4K", "1080p", "720p"], id: \.self) { quality in
                                        let count = fetchedStreams.filter { quality.isEmpty || $0.quality == quality }.count
                                        if count > 0 {
                                            MHChipButton(title: "\(quality.isEmpty ? tr("All") : quality) \(count)",
                                                         isSelected: qualityFilter == quality, accent: theme.accent) {
                                                qualityFilter = quality
                                            }
                                        }
                                    }
                                }

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 18) {
                                        ForEach(shownStreams) { source in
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
                        }

                        if castFailed {
                            MHRetryView(message: "Couldn't load the cast.") {
                                Task {
                                    let cast = await TMDBService.fetchCast(imdbId: item.id, type: item.type)
                                    tmdbCast = cast ?? []
                                    castFailed = cast == nil
                                }
                            }
                        }

                        if !tmdbCast.isEmpty {
                            VStack(alignment: .leading, spacing: 14) {
                                MHSectionTitle(title: tr("CAST"))

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 22) {
                                        ForEach(tmdbCast) { actor in
                                            NavigationLink {
                                                PersonView(personId: actor.id, name: actor.name, cinemeta: cinemeta)
                                            } label: {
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
                                            .buttonStyle(MHFlatButtonStyle())
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }

                        if !similarItems.isEmpty {
                            VStack(alignment: .leading, spacing: 14) {
                                MHSectionTitle(title: tr("MORE LIKE THIS"))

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
        .task(id: item.id) {
            cleanBackdrop = await textlessBackdrop(id: item.id, isSeries: item.type == "series")
        }
        .task {
            if let fetched = await cinemeta.fetchDetail(type: item.type, id: item.id) {
                detailedItem = fetched
                if let firstSeason = availableSeasons.first {
                    selectedSeason = firstSeason
                }
                // Terug naar de aflevering die je het laatst startte
                if let last = PlaybackProgress.lastEpisode(of: item.id), availableSeasons.contains(last.season) {
                    selectedSeason = last.season
                    selectedEpisode = last.episode
                }
            }
            else if iptvID != nil {
                selectedSeason = availableSeasons.first ?? 1
                selectedEpisode = episodesForSelectedSeason.first?.episode ?? 1
            }
            async let castLoad = TMDBService.fetchCast(imdbId: item.id, type: item.type)
            async let streamsLoad: Void = item.type == "series" || iptvID != nil ? () : loadStreams()
            let cast = await castLoad
            tmdbCast = cast ?? []
            castFailed = cast == nil
            _ = await streamsLoad
        }
        .fullScreenCover(isPresented: $showPlayer) {
            if let url = activeStreamURL {
                AetherEnginePlayerView(
                    url: url,
                    title: activeStreamTitle,
                    subtitleURL: selectedSubtitleURL,
                    subtitles: subtitles,
                    quality: activeQuality,
                    info: activeInfo,
                    progressKey: activeProgressKey,
                    onNext: upNext == nil ? nil : { Task { await playNext() } }
                )
                .id(activeProgressKey)
            }
        }
        .alert(tr("Externe speler niet geopend"), isPresented: $showInfoAlert) {
            Button(tr("OK"), role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
    }

    private var castAvatarSize: CGFloat {
        #if os(tvOS)
        170
        #else
        64
        #endif
    }

    private var castWidth: CGFloat {
        #if os(tvOS)
        210
        #else
        76
        #endif
    }

    /// IPTV: ophalen en meteen afspelen.
    private func playNow() async {
        guard !isLoadingStreams else { return }
        await loadStreams()
        guard let stream = fetchedStreams.first else { return }
        playStream(urlString: stream.url, title: current.type == "series"
            ? "\(current.name) · S\(selectedSeason)E\(selectedEpisode)" : current.name)
    }

    private func loadStreams() async {
        isLoadingStreams = true
        defer { isLoadingStreams = false }
        if let iptvID {
            fetchedStreams = await MediaServerService.iptvStreams(
                title: current.name,
                season: current.type == "series" ? selectedSeason : nil,
                episode: current.type == "series" ? selectedEpisode : nil,
                id: iptvID)
            await loadSubtitleList()
            return
        }
        fetchedStreams = await StreamFetcherService.fetchStreams(
            type: current.type,
            imdbId: current.id,
            title: current.name,
            season: current.type == "series" ? selectedSeason : nil,
            episode: current.type == "series" ? selectedEpisode : nil,
            store: sourcesStore
        )
        await loadSubtitleList()
    }

    /// Ondertitels horen bij de film of bij de gekozen aflevering.
    private func loadSubtitleList() async {
        selectedSubtitleURL = nil
        subtitles = []
        guard useOpenSubtitlesAddon else { return }
        let id = current.type == "series" ? "\(current.id):\(selectedSeason):\(selectedEpisode)" : current.id
        let own = await OpenSubtitlesAccount.search(id: id, language: subtitlesLanguage)
        subtitles = own + (await OpenSubtitlesService.fetchSubtitles(
            type: current.type, imdbId: id, preferredLanguage: subtitlesLanguage))
        // Alleen automatisch kiezen als de taal klopt met je instelling
        if let code = OpenSubtitlesService.languageCode(for: subtitlesLanguage),
           let first = subtitles.first(where: { $0.lang == code }) {
            selectedSubtitleURL = URL(string: first.url)
        }
    }

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }.map { String($0).uppercased() }
        return letters.joined()
    }

    /// Zoekt de volgende aflevering, alleen op je eigen mediaservers.
    private func prepareNext() async {
        upNext = nil
        guard current.type == "series" else { return }
        let ordered = allRegularEpisodes.sorted {
            ($0.season ?? 0, $0.episode ?? 0) < ($1.season ?? 0, $1.episode ?? 0)
        }
        guard let next = ordered.first(where: {
                  ($0.season ?? 0, $0.episode ?? 0) > (selectedSeason, selectedEpisode)
              }),
              let season = next.season, let episode = next.episode else { return }
        let streams: [FetchedStream]
        if let iptvID {
            streams = await MediaServerService.iptvStreams(title: current.name, season: season, episode: episode, id: iptvID)
        } else {
            streams = await MediaServerService.fetchOwnServerStreams(
                title: current.name, season: season, episode: episode, store: sourcesStore)
        }
        if !streams.isEmpty { upNext = (season, episode, streams) }
    }

    private func playNext() async {
        guard let next = upNext, let stream = next.streams.first else { return }
        upNext = nil
        selectedSeason = next.season
        selectedEpisode = next.episode
        episodeChosen = true
        fetchedStreams = next.streams
        await loadSubtitleList()
        playStream(urlString: stream.url, title: "\(current.name) · S\(next.season)E\(next.episode)")
    }

    private func playStream(urlString: String, title: String) {
        // IPTV blijft apart: niet in 'Verder kijken' op Home.
        if iptvID == nil {
            hubStore.markAsWatched(current)
        } else {
            IPTVStore.markPlayed(series: current.type == "series")
        }
        activeProgressKey = current.id
        if current.type == "series" {
            activeProgressKey += ":\(selectedSeason):\(selectedEpisode)"
            PlaybackProgress.setLastEpisode(of: current.id, season: selectedSeason, episode: selectedEpisode)
            hubStore.markEpisodeWatched(
                seriesId: current.id,
                season: selectedSeason,
                episode: selectedEpisode
            )
        }
        let finalURLString = downloadManager.localFileURL(for: urlString)?.absoluteString ?? urlString
        activeStreamTitle = title
        let chosen = fetchedStreams.first { $0.url == urlString }
        activeQuality = chosen?.quality ?? ""
        let upper = (chosen?.filename ?? "").uppercased()
        let tags = ["HEVC", "H265", "H264", "AV1", "HDR", "REMUX", "ATMOS", "DTS", "DDP", "AAC"].filter { upper.contains($0) }
        activeInfo = ([chosen?.fileSize ?? "", activeQuality] + tags).filter { !$0.isEmpty }.joined(separator: " · ")
        Task { await prepareNext() }
        PlayerRouter.play(
            urlString: finalURLString,
            title: title,
            engine: (iptvID == nil ? nil : VideoPlayerType(rawValue: iptvPlayer)) ?? (alwaysUseVLC ? .vlc : selectedPlayer),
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
                .clipShape(Capsule())
                .overlay(
                    Capsule()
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

    private var words: Set<String> {
        Set(source.filename.uppercased().split { !$0.isLetter && !$0.isNumber && $0 != "+" }.map(String.init))
    }

    private var audio: String {
        let name = source.filename.uppercased()
        var format = ""
        if words.contains("ATMOS") { format = "Atmos" }
        else if words.contains("TRUEHD") { format = "TrueHD" }
        else if name.contains("DTS-HD") || name.contains("DTS.HD") { format = "DTS-HD" }
        else if words.contains("DTS") { format = "DTS" }
        else if name.contains("DDP") || name.contains("DD+") || name.contains("EAC3") { format = "DD+" }
        else if name.contains("AAC") { format = "AAC" }
        let channels = ["7.1", "5.1", "2.0"].first { name.contains($0) } ?? ""
        return [format, channels].filter { !$0.isEmpty }.joined(separator: " ")
    }

    private var video: String {
        var list: [String] = []
        if words.contains("DV") || words.contains("DOVI") { list.append("Dolby Vision") }
        if !words.isDisjoint(with: ["HDR", "HDR10", "HDR10+"]) { list.append("HDR") }
        if words.contains("REMUX") { list.append("Remux") }
        return list.joined(separator: " · ")
    }

    private var languages: String {
        let map = [("NL", "Dutch"), ("DUTCH", "Dutch"), ("ENG", "English"), ("ITA", "Italian"),
                   ("FRE", "French"), ("FRENCH", "French"), ("GER", "German"), ("GERMAN", "German"),
                   ("SPA", "Spanish"), ("LAT", "Spanish"), ("RUS", "Russian"), ("MULTI", "Multi")]
        var list: [String] = []
        for (tag, name) in map where words.contains(tag) && !list.contains(name) { list.append(name) }
        return list.joined(separator: " / ")
    }

    private func pill(_ text: String) -> some View {
        Text(text)
            .font(.caption2.bold())
            .fixedSize()
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.white.opacity(0.18), in: Capsule())
    }

    var body: some View {
        Button(action: onPlay) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(source.quality).font(.title3.weight(.heavy))
                    Spacer()
                    if source.isBest {
                        Text("★ MediaHub Pick")
                            .font(.caption2.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(theme.accent, in: RoundedRectangle(cornerRadius: 6))
                            .foregroundStyle(.black)
                    }
                }
                Text(source.filename.replacingOccurrences(of: ".", with: " "))
                    .font(.caption.weight(.semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if !languages.isEmpty {
                    Label(languages, systemImage: "speaker.wave.2").font(.caption2.bold()).lineLimit(1)
                }
                if !video.isEmpty {
                    Text(video).font(.caption2).opacity(0.75)
                }
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    Text(source.provider).font(.caption2).opacity(0.7).lineLimit(1)
                    Spacer()
                    if !audio.isEmpty { pill(audio) }
                    if let size = source.fileSize, !size.isEmpty { pill(size) }
                }
            }
            .foregroundStyle(.white)
            .padding(22)
            #if os(tvOS)
            .frame(width: 520, height: 260, alignment: .topLeading)
            #else
            .frame(width: 310, height: 170, alignment: .topLeading)
            #endif
            .background(Color.white.opacity(isFocused ? 0.22 : 0.1), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white, lineWidth: isFocused ? 4 : 0))
        }
        .buttonStyle(MHFlatButtonStyle())
        .focused($isFocused)
    }
}

struct MHRoundButton: View {
    let icon: String
    let action: () -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.headline)
                .frame(width: size, height: size)
                .foregroundStyle(isFocused ? Color.black : Color.white)
                .background(isFocused ? Color.white : Color.white.opacity(0.18), in: Circle())
                .scaleEffect(isFocused ? 1.08 : 1.0)
                .animation(.easeOut(duration: 0.14), value: isFocused)
        }
        .buttonStyle(MHFlatButtonStyle())
        .focused($isFocused)
    }

    private var size: CGFloat {
        #if os(tvOS)
        70
        #else
        44
        #endif
    }
}

struct MHSeasonTab: View {
    let title: String
    let isSelected: Bool
    let accent: Color
    let action: () -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Text(title)
                    .font(.subheadline.weight(isSelected ? .bold : .semibold))
                    .foregroundStyle(isFocused ? Color.black : Color.white.opacity(isSelected ? 1 : 0.65))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(isFocused ? Color.white : Color.clear, in: Capsule())
                Rectangle()
                    .fill(isSelected ? accent : Color.clear)
                    .frame(height: 4)
                    .padding(.horizontal, 14)
            }
            .fixedSize()
        }
        .buttonStyle(MHFlatButtonStyle())
        .focused($isFocused)
    }
}

struct EpisodeCardView: View {
    let episode: CinemetaEpisode
    let seriesName: String
    let theme: AppTheme
    var isSelected: Bool = false
    var isWatched: Bool = false
    @Environment(\.isFocused) private var isFocused
    @AppStorage("spoilerShield") private var spoilerShield = false
    private var hidden: Bool { spoilerShield && !isWatched }

    private var cardWidth: CGFloat {
        #if os(tvOS)
        480
        #else
        260
        #endif
    }

    private var imageHeight: CGFloat { cardWidth * 9 / 16 }

    // "released" begint met yyyy-MM-dd, dus tekst vergelijken volstaat
    private var isUpcoming: Bool {
        guard let raw = episode.released, raw.count >= 10 else { return false }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return String(raw.prefix(10)) > formatter.string(from: Date())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            AsyncImage(url: URL(string: episode.thumbnail ?? "")) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                ZStack {
                    Color.white.opacity(0.1)
                    Text(seriesName)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .padding()
                }
            }
            .blur(radius: hidden ? 30 : 0)
            .frame(width: cardWidth, height: imageHeight)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(alignment: .topTrailing) {
                if isWatched {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Color.green)
                        .padding(10)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isFocused ? Color.white : (isSelected ? theme.accent : Color.clear), lineWidth: isFocused ? 5 : 3)
            )

            if let date = episode.formattedDate {
                Text(date)
                    .font(.caption2)
                    .opacity(0.7)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }

            Text("\(episode.episode ?? 1). \(episode.displayTitle)")
                .font(.caption.weight(.bold))
                .lineLimit(1)

            if !hidden, let overview = episode.overview, !overview.isEmpty {
                Text(overview)
                    .font(.caption2)
                    .opacity(0.8)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
            }

            if isUpcoming {
                Text("Binnenkort beschikbaar")
                    .font(.caption2.weight(.semibold))
                    .opacity(0.65)
            }
        }
        .foregroundStyle(.white)
        .frame(width: cardWidth, alignment: .topLeading)
    }
}

/// Rustige kop met een accentstreepje voor de secties op de detailpagina.
struct MHSectionTitle: View {
    let title: String
    var detail = ""
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue

    #if os(tvOS)
    private let size: CGFloat = 30
    #else
    private let size: CGFloat = 18
    #endif

    /// Teksten in hoofdletters worden gewone zinnen.
    private var text: String {
        title == title.uppercased() ? String(title.prefix(1)) + title.dropFirst().lowercased() : title
    }

    var body: some View {
        HStack(spacing: size * 0.45) {
            Capsule()
                .fill((AppTheme(rawValue: appThemeRaw) ?? .mediaHub).accent)
                .frame(width: size * 0.16, height: size)
            Text(text)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(.white)
            if !detail.isEmpty {
                Text(detail)
                    .font(.system(size: size * 0.75, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
    }
}

/// Achtergrondfoto die na 2 seconden langzaam zoomt en wisselt tussen TMDB-beelden.
struct MHMovingBackdrop: View {
    let imdbId: String
    let type: String
    let fallback: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var picture: UIImage?
    @State private var step = 0
    @State private var zoomed = false

    var body: some View {
        Color(hex: "#111820")
            .overlay {
                AsyncImage(url: URL(string: fallback)) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color.clear
                }
            }
            .overlay {
                if let picture {
                    Image(uiImage: picture)
                        .resizable()
                        .scaledToFill()
                        .scaleEffect(zoomed ? 1.12 : 1.0)
                        .id(step)
                        .transition(.opacity)
                }
            }
            .clipped()
            .task(id: imdbId) { await play() }
    }

    private func load(_ link: String) async -> UIImage? {
        guard let url = URL(string: link),
              let (data, _) = try? await URLSession.shared.data(from: url) else { return nil }
        return UIImage(data: data)
    }

    private func play() async {
        picture = nil
        guard !reduceMotion else { return }
        var links = await TMDBService.fetchBackdrops(imdbId: imdbId, type: type)
        if links.isEmpty { links = [fallback] }
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        var index = 0
        while !Task.isCancelled {
            if let next = await load(links[index % links.count]) {
                withAnimation(.easeInOut(duration: 1.2)) {
                    zoomed = false
                    picture = next
                    step += 1
                }
                // Even wachten zodat de nieuwe foto er staat voor de zoom begint
                try? await Task.sleep(nanoseconds: 100_000_000)
                withAnimation(.linear(duration: 8)) { zoomed = true }
            }
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            index += 1
        }
    }
}

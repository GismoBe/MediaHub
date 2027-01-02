import SwiftUI
import Combine

struct ContentView: View {
    @StateObject private var cinemeta = CinemetaService()
    @StateObject private var sourcesStore = StreamingSourcesStore()
    @StateObject private var hubStore = MediaHubStore()
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("autoSelectDefaultProfile") private var autoSelectDefault: Bool = false
    @AppStorage("defaultProfileId") private var defaultProfileId: String = ""
    @State private var didSelectProfile = false

    private let bgColor = Color(hex: "#0B1017")
    private var theme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .mediaHub
    }

    var body: some View {
        ZStack {
            bgColor.ignoresSafeArea()

            if hubStore.profiles.isEmpty || (!didSelectProfile && !autoSelectDefault) {
                ProfilePickerView {
                    withAnimation(.easeInOut) {
                        didSelectProfile = true
                    }
                }
            } else {
                mainMenu
                .id(appLanguage)
                .onAppear {
                    if autoSelectDefault,
                       !defaultProfileId.isEmpty,
                       hubStore.profiles.contains(where: { $0.id == defaultProfileId && ($0.pin ?? "").isEmpty }) {
                        hubStore.activeProfileId = defaultProfileId
                    }
                }
            }
        }
        .tint(theme.accent)
        .environmentObject(sourcesStore)
        .environmentObject(hubStore)
        .preferredColorScheme(.dark)
        .task {
            await cinemeta.loadCatalogs()
        }
    }

    @AppStorage("appLanguage") private var appLanguage = "nl"

    #if os(tvOS)
    @State private var tab = 0

    private var mainMenu: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    MHBundleImage(name: "mh_logo_header")
                        .scaledToFit()
                        .contrast(1.25)        // maakt een donkere logo-achtergrond zwart
                        .blendMode(.screen)    // zwart wordt onzichtbaar
                        .frame(width: 240, height: 64, alignment: .leading)
                        .padding(.trailing, 30)
                    menuButton(0, "Home", "house")
                    menuButton(1, "Search", "magnifyingglass")
                    menuButton(2, "Discover", "safari")
                    menuButton(3, "My List", "bookmark")
                    if !hubStore.activeProfile.isKids { menuButton(6, "Live TV", "tv") }
                    menuButton(4, "Settings", "gearshape")
                    Spacer()
                    Button { tab = 5 } label: {
                        MHMenuLabel(title: "\(UserDefaults.standard.string(forKey: "profileEmoji_\(hubStore.activeProfile.id)") ?? "👤")  \(hubStore.activeProfile.name)",
                                    icon: "chevron.down", isSelected: tab == 5)
                    }
                    .buttonStyle(MHFlatButtonStyle())
                }
                .padding(.horizontal, 40)
                .padding(.vertical, 16)
                .focusSection()

                Group {
                    switch tab {
                    case 1: SearchView(cinemeta: cinemeta)
                    case 2: BrowseView(cinemeta: cinemeta)
                    case 3: MyListView(cinemeta: cinemeta)
                    case 4: SettingsView()
                    case 5: SwitchProfileView()
                    case 6: if !hubStore.activeProfile.isKids { LiveTVView() }
                    default: DiscoverView(cinemeta: cinemeta)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .focusSection()
            }
            .background(MHBackground())
            .onExitCommand(perform: tab == 0 ? nil : { tab = 0 })
        }
    }

    private func menuButton(_ index: Int, _ title: String, _ icon: String) -> some View {
        Button {
            tab = index
        } label: {
            MHMenuLabel(title: title, icon: icon, isSelected: tab == index)
        }
        .buttonStyle(MHFlatButtonStyle())
    }
    #else
    private var mainMenu: some View {
                TabView {
                    NavigationStack {
                        DiscoverView(cinemeta: cinemeta)
                    }
                    .tabItem {
                        Label("Home", systemImage: "house")
                    }

                    NavigationStack {
                        SearchView(cinemeta: cinemeta)
                    }
                    .tabItem {
                        Label("Search", systemImage: "magnifyingglass")
                    }

                    NavigationStack {
                        BrowseView(cinemeta: cinemeta)
                    }
                    .tabItem {
                        Label("Discover", systemImage: "safari")
                    }

                    NavigationStack {
                        MyListView(cinemeta: cinemeta)
                    }
                    .tabItem {
                        Label("My List", systemImage: "bookmark")
                    }

                    NavigationStack {
                        SettingsView()
                    }
                    .tabItem {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
                .toolbarBackground(.hidden, for: .tabBar)
    }
    #endif
}

struct MHMenuLabel: View {
    let title: String
    let icon: String
    let isSelected: Bool
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
            Text(tr(title)).lineLimit(1)
        }
            .fixedSize()
            .font(.system(size: 26, weight: .semibold))
            .foregroundStyle(isFocused ? Color.black : .white.opacity(isSelected ? 1 : 0.7))
            .padding(.horizontal, 24)
            .padding(.vertical, 13)
            .background(isFocused ? Color.white : .clear, in: RoundedRectangle(cornerRadius: 14))
            .overlay(alignment: .bottom) {
                if isSelected && !isFocused {
                    Capsule().fill(.white).frame(height: 4).padding(.horizontal, 24)
                }
            }
    }
}

enum MediaFilterHelper {
    static func apply(
        to items: [MediaItem],
        isKidsProfile: Bool,
        minImdbRating: Double,
        hideAnime: Bool,
        hideIndianCinema: Bool,
        hideTalkNewsReality: Bool,
        hiddenLanguagesRaw: String
    ) -> [MediaItem] {
        let isKidsProfile = isKidsProfile || UserDefaults.standard.bool(forKey: "kidsModeDefault")
        let hiddenLangs = Set(
            hiddenLanguagesRaw
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
                .filter { !$0.isEmpty }
        )

        return items.filter { item in
            if minImdbRating > 0 {
                let score = Double(item.imdbRating ?? "0") ?? 0
                if score < minImdbRating { return false }
            }

            let genresLower = (item.genres ?? []).map { $0.lowercased() }
            let combinedText = "\(item.name) \(item.description ?? "") \(genresLower.joined(separator: " "))".lowercased()

            if hideAnime && genresLower.contains(where: { $0.contains("anime") }) {
                return false
            }

            if hideIndianCinema {
                let indianTerms = ["bollywood", "hindi", "telugu", "tamil", "malayalam", "indian"]
                if indianTerms.contains(where: { combinedText.contains($0) }) {
                    return false
                }
            }

            if hideTalkNewsReality {
                let blockedTV = ["talk-show", "talk show", "news", "reality-tv", "reality"]
                if blockedTV.contains(where: { b in genresLower.contains(where: { $0.contains(b) }) }) {
                    return false
                }
            }

            if !hiddenLangs.isEmpty {
                if hiddenLangs.contains(where: { combinedText.contains($0) }) {
                    return false
                }
            }

            if isKidsProfile {
                let blockedKids = ["horror", "crime", "thriller"]
                if genresLower.contains(where: { g in blockedKids.contains(g) }) {
                    return false
                }
            }

            return true
        }
    }
}

struct DiscoverView: View {
    @State private var resumeBadges: [String: String] = [:]
    @ObservedObject var cinemeta: CinemetaService
    @EnvironmentObject var hubStore: MediaHubStore
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("minImdbRating") private var minImdbRating: Double = 0.0
    @AppStorage("hideAnime") private var hideAnime: Bool = false
    @AppStorage("hideIndianCinema") private var hideIndianCinema: Bool = false
    @AppStorage("hideTalkNewsReality") private var hideTalkNewsReality: Bool = false
    @AppStorage("hiddenLanguages") private var hiddenLanguagesRaw: String = ""
    @AppStorage("rotateHomeBanner") private var rotateHomeBanner: Bool = true
    @State private var heroIndex = 0
    @AppStorage("kidsModeDefault") private var kidsModeDefault = false
    @State private var comingSoon: [MediaItem] = []
    @State private var badges: [String: String] = [:]
    @State private var becauseYouWatched: [MediaItem] = []

    private let bannerTimer = Timer.publish(every: 6, on: .main, in: .common).autoconnect()
    private let bgColor = Color(hex: "#0B1017")

    private var theme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .mediaHub
    }

    private func applyFilters(_ items: [MediaItem]) -> [MediaItem] {
        MediaFilterHelper.apply(
            to: items,
            isKidsProfile: hubStore.activeProfile.isKids,
            minImdbRating: minImdbRating,
            hideAnime: hideAnime,
            hideIndianCinema: hideIndianCinema,
            hideTalkNewsReality: hideTalkNewsReality,
            hiddenLanguagesRaw: hiddenLanguagesRaw
        )
    }

    private var heroItems: [MediaItem] {
        Array(applyFilters(cinemeta.movies).prefix(5))
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            MHTabBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 36) {
                    if cinemeta.isLoading {
                        ProgressView("Laden...")
                            .tint(theme.accent)
                            .frame(maxWidth: .infinity, minHeight: 360)
                    } else {
                        if cinemeta.loadFailed {
                            MHRetryView(message: "Couldn't load films and series.") {
                                Task { await cinemeta.loadCatalogs() }
                            }
                        }

                        #if !os(tvOS)
                        if !heroItems.isEmpty {
                            TabView(selection: $heroIndex) {
                                ForEach(Array(heroItems.enumerated()), id: \.element.id) { idx, item in
                                    HeroBannerView(item: item, cinemeta: cinemeta, theme: theme, height: 360)
                                        .tag(idx)
                                }
                            }
                            .tabViewStyle(.page(indexDisplayMode: .automatic))
                            .frame(height: 360)
                            .onReceive(bannerTimer) { _ in
                                guard rotateHomeBanner, heroItems.count > 1 else { return }
                                withAnimation(.easeInOut(duration: 0.45)) {
                                    heroIndex = (heroIndex + 1) % heroItems.count
                                }
                            }
                        }
                        #else
                        if !heroItems.isEmpty {
                            let safeIndex = min(heroIndex, heroItems.count - 1)
                            HeroBannerView(item: heroItems[safeIndex], cinemeta: cinemeta, theme: theme, height: 700)
                                .id(heroItems[safeIndex].id)
                                .transition(.opacity)
                                .padding(.horizontal, -80)
                                .overlay(alignment: .bottomTrailing) {
                                    HStack(spacing: 10) {
                                        ForEach(0..<heroItems.count, id: \.self) { n in
                                            Capsule()
                                                .fill(Color.white.opacity(n == safeIndex ? 1 : 0.35))
                                                .frame(width: n == safeIndex ? 34 : 12, height: 12)
                                        }
                                    }
                                    .padding(30)
                                }
                        }
                        #endif

                        if !hubStore.continueWatching.isEmpty {
                            if let last = hubStore.continueWatching.first {
                                MHResumeCard(item: last, cinemeta: cinemeta)
                            }
                            PosterRow(
                                title: "CONTINUE WATCHING",
                                subtitle: "Pick up where you left off",
                                items: hubStore.continueWatching,
                                cinemeta: cinemeta,
                                badges: resumeBadges
                            )
                            // Opnieuw uitlezen als je van de speler terugkomt
                            .onAppear { resumeBadges = makeResumeBadges() }
                            .onChange(of: hubStore.continueWatching) { _, _ in resumeBadges = makeResumeBadges() }
                        }

                        if !comingSoon.isEmpty && !hubStore.activeProfile.isKids && !kidsModeDefault {
                            PosterRow(title: "COMING SOON", subtitle: "New films",
                                      items: comingSoon, cinemeta: cinemeta, badges: badges)
                        }

                        if let last = hubStore.continueWatching.first,
                           !becauseYouWatched.isEmpty, !hubStore.activeProfile.isKids {
                            PosterRow(title: "\(tr("BECAUSE YOU WATCHED")) \(last.name.uppercased())",
                                      items: becauseYouWatched, cinemeta: cinemeta)
                        }

                        #if os(tvOS)
                        if !cinemeta.movies.isEmpty {
                            Top10Row(items: applyFilters(cinemeta.movies), cinemeta: cinemeta)
                        }
                        #endif

                        ForEach(hubStore.homeRows.filter { $0.isEnabled }) { row in
                            let items = applyFilters(itemsForRow(row.id))
                            if !items.isEmpty {
                                PosterRow(
                                    title: row.title.uppercased(),
                                    subtitle: subtitleForRow(row.id),
                                    items: items,
                                    cinemeta: cinemeta
                                )
                            }
                        }
                    }
                }
                .padding(.bottom, 48)
            }

        }
        #if os(tvOS)
        .task(id: "\(heroIndex)-\(rotateHomeBanner)") {
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled, rotateHomeBanner, heroItems.count > 1 else { return }
            withAnimation(.easeInOut(duration: 0.6)) {
                heroIndex = (heroIndex + 1) % heroItems.count
            }
        }
        #endif
        .task {
            let result = await HomeFeedService.comingSoon()
            comingSoon = result.items
            badges = result.badges
        }
        .task(id: hubStore.continueWatching.first?.id) {
            guard let last = hubStore.continueWatching.first else {
                becauseYouWatched = []
                return
            }
            becauseYouWatched = await HomeFeedService.recommendations(for: last)
        }
        #if !os(tvOS)
        .navigationTitle(tr("MediaHub"))
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private func subtitleForRow(_ id: String) -> String? {
        switch id {
        case "trendingMovies": return "Popular right now"
        case "popularMovies":  return "Handpicked films"
        case "trendingSeries": return "Your shows and new series"
        case "topRated":       return "Highest rated on IMDb"
        default: return nil
        }
    }

    /// "Hervatten · 12:14" per titel, met de aflevering erbij voor series.
    private func makeResumeBadges() -> [String: String] {
        var result: [String: String] = [:]
        for item in hubStore.continueWatching {
            var key = item.id
            var episode = ""
            if item.type == "series", let last = PlaybackProgress.lastEpisode(of: item.id) {
                key += ":\(last.season):\(last.episode)"
                episode = " · S\(last.season)E\(last.episode)"
            }
            guard let position = PlaybackProgress.position(for: key) else { continue }
            let t = Int(position)
            let time = t >= 3600
                ? String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60)
                : String(format: "%d:%02d", t / 60, t % 60)
            result[item.id] = tr("Resume") + episode + " · " + time
        }
        return result
    }

    private func itemsForRow(_ id: String) -> [MediaItem] {
        switch id {
        case "trendingMovies": return cinemeta.movies
        case "popularMovies":  return Array(cinemeta.movies.reversed())
        case "trendingSeries": return cinemeta.series
        case "topRated":
            return (cinemeta.movies + cinemeta.series)
                .sorted { (Double($0.imdbRating ?? "0") ?? 0) > (Double($1.imdbRating ?? "0") ?? 0) }
        default: return []
        }
    }
}

struct HeroBannerView: View {
    let item: MediaItem
    @ObservedObject var cinemeta: CinemetaService
    @EnvironmentObject var hubStore: MediaHubStore
    @Environment(\.openURL) var openURL
    @AppStorage("playTrailers") private var playTrailers: Bool = false
    let theme: AppTheme
    var height: CGFloat = 360

    @FocusState private var isMyListFocused: Bool
    @FocusState private var isTrailerFocused: Bool

    private let bgColor = Color(hex: "#0B1017")
    @State private var overview = ""

    #if os(tvOS)
    private let heroTitleSize: CGFloat = 68
    private let heroInset: CGFloat = 120
    #else
    private let heroTitleSize: CGFloat = 32
    private let heroInset: CGFloat = 20
    #endif

    private var trailerURL: URL? {
        if let source = item.trailers?.first?.source, !source.isEmpty {
            return URL(string: "https://www.youtube.com/watch?v=\(source)")
        }
        return nil
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImage(url: URL(string: item.background ?? item.poster ?? "")) { image in
                image
                    .resizable()
                    .scaledToFill()
            } placeholder: {
                Color(hex: "#111820")
            }
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .clipped()
            .overlay(LinearGradient(colors: [.black.opacity(0.85), .black.opacity(0.4), .clear],
                                    startPoint: .leading, endPoint: .center))
            .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.12),
                                         .init(color: .black, location: 0.7), .init(color: .clear, location: 1)],
                                 startPoint: .top, endPoint: .bottom))

            VStack(alignment: .leading, spacing: 10) {
                TitleLogo(item: item, fontSize: heroTitleSize)

                HStack(spacing: 10) {
                    if let rating = item.imdbRating, !rating.isEmpty {
                        Label(rating, systemImage: "star.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(.yellow)
                    }
                    if let year = item.releaseInfo, !year.isEmpty {
                        Text(year)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    Text(item.type.uppercased())
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.18))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }

                if let desc = overview.isEmpty ? item.description : overview, !desc.isEmpty {
                    Text(desc)
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(3)
                        .frame(maxWidth: 850, alignment: .leading)
                }

                HStack(spacing: 14) {
                    MHHeroDetailsLink(item: item, cinemeta: cinemeta, accent: theme.accent)

                    Button {
                        hubStore.toggleMyList(item)
                    } label: {
                        MHPillLabel(
                            title: hubStore.isInMyList(item) ? "In My List" : "My List",
                            icon: hubStore.isInMyList(item) ? "checkmark" : "plus",
                            isPrimary: false,
                            accent: theme.accent,
                            isFocused: isMyListFocused
                        )
                    }
                    .buttonStyle(MHFlatButtonStyle())
                    .mhDisableNativeFocusEffect()
                    .focused($isMyListFocused)

                    if playTrailers, let tURL = trailerURL {
                        Button {
                            openURL(tURL)
                        } label: {
                            MHPillLabel(
                                title: "Trailer",
                                icon: "film",
                                isPrimary: false,
                                accent: theme.accent,
                                isFocused: isTrailerFocused
                            )
                        }
                        .buttonStyle(MHFlatButtonStyle())
                        .mhDisableNativeFocusEffect()
                        .focused($isTrailerFocused)
                    }
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, heroInset)
            .padding(.bottom, 60)
            .frame(maxWidth: .infinity, alignment: .leading)
            #if os(tvOS)
            // Vangt 'omhoog' vanaf elke cover op, niet alleen vanaf de linkse
            .focusSection()
            #endif
        }
        .task(id: item.id) {
            overview = ""
            overview = await TMDBService.fetchOverview(imdbId: item.id, type: item.type)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
    }
}

struct MHHeroDetailsLink: View {
    let item: MediaItem
    @ObservedObject var cinemeta: CinemetaService
    let accent: Color
    @FocusState private var isFocused: Bool

    var body: some View {
        NavigationLink {
            MediaDetailView(item: item, cinemeta: cinemeta)
        } label: {
            MHPillLabel(
                title: "Details",
                icon: "play.fill",
                isPrimary: true,
                accent: accent,
                isFocused: isFocused
            )
        }
        .buttonStyle(MHFlatButtonStyle())
        .mhDisableNativeFocusEffect()
        .focused($isFocused)
    }
}

struct MHPillLabel: View {
    let title: String
    let icon: String
    let isPrimary: Bool
    let accent: Color
    var isFocused: Bool = false

    @Environment(\.isFocused) private var buttonFocused

    private var focused: Bool { isFocused || buttonFocused }

    var body: some View {
        Label(tr(title), systemImage: icon)
            .font(.subheadline.bold())
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .background(focused ? Color.white : (isPrimary ? accent : Color.white.opacity(0.16)))
            .foregroundStyle(focused || isPrimary ? .black : .white)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(focused ? Color.white : Color.clear, lineWidth: 2.5)
            )
            .scaleEffect(focused ? 1.05 : 1.0)
            .animation(.easeOut(duration: 0.14), value: focused)
    }
}

struct PosterRow: View {
    let title: String
    var subtitle: String? = nil
    let items: [MediaItem]
    @ObservedObject var cinemeta: CinemetaService
    var badges: [String: String] = [:]

    private var rowTitleSize: CGFloat {
        #if os(tvOS)
        36
        #else
        20
        #endif
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(tr(title))
                    .font(.system(size: rowTitleSize, weight: .heavy))
                    .tracking(0.5)
                    .foregroundStyle(.white)

                if let subtitle = subtitle {
                    Text(tr(subtitle))
                        .font(.system(size: rowTitleSize * 0.65, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
            .padding(.horizontal, 40)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 36) {
                    ForEach(items) { item in
                        MHPosterLink(item: item, cinemeta: cinemeta, badge: badges[item.id], expands: true)
                    }
                }
                .padding(.leading, 40)
                .padding(.trailing, 460)
                .padding(.vertical, 30)
            }
            .scrollClipDisabled()
            #if os(tvOS)
            .focusSection()
            #endif
        }
    }
}

struct MHPosterLink: View {
    let item: MediaItem
    @ObservedObject var cinemeta: CinemetaService
    var badge: String? = nil
    var expands: Bool = false
    @FocusState private var isFocused: Bool

    var body: some View {
        NavigationLink {
            MediaDetailView(item: item, cinemeta: cinemeta)
        } label: {
            PosterCard(item: item, isFocused: isFocused, badge: badge, expands: expands)
        }
        .buttonStyle(MHFlatButtonStyle())
        .mhDisableNativeFocusEffect()
        .focused($isFocused)
    }
}

struct PosterCard: View {
    let item: MediaItem
    var isFocused: Bool = false
    var badge: String? = nil
    var expands: Bool = false
    var size: CGSize? = nil

    private var isWide: Bool {
        #if os(tvOS)
        expands && isFocused && item.background != nil
        #else
        false
        #endif
    }

    private var imageURL: URL? {
        let poster = (item.poster ?? "").replacingOccurrences(of: "/poster/medium/", with: "/poster/large/")
        return URL(string: isWide ? (item.background ?? poster) : poster)
    }

    private var cardWidth: CGFloat {
        if isWide { return 700 }
        return size?.width ?? posterWidth
    }

    private var posterWidth: CGFloat {
        #if os(tvOS)
        290
        #else
        140
        #endif
    }

    private var cardHeight: CGFloat {
        #if os(tvOS)
        430
        #else
        210
        #endif
    }

    #if os(tvOS)
    private let radius: CGFloat = 28
    private let infoFont: Font = .system(size: 22, weight: .semibold)
    #else
    private let radius: CGFloat = 16
    private let infoFont: Font = .system(size: 11, weight: .semibold)
    #endif

    private var genre: String? {
        guard let first = item.genres?.first else { return nil }
        if TMDBService.language.hasPrefix("en") { return first }
        let dutch = ["Action": "Actie", "Adventure": "Avontuur", "Animation": "Animatie", "Comedy": "Komedie",
                     "Crime": "Misdaad", "Documentary": "Documentaire", "Family": "Familie",
                     "History": "Historisch", "Music": "Muziek", "Mystery": "Mysterie",
                     "Romance": "Romantiek", "War": "Oorlog", "Sci-Fi": "Sciencefiction"]
        return dutch[first] ?? first
    }

    private var infoLine: some View {
        HStack(spacing: 6) {
            if let rating = item.imdbRating, !rating.isEmpty {
                Image(systemName: "star.fill").foregroundStyle(Color(hex: "#FFD97A"))
                Text(rating)
            }
            if let text = genre ?? item.releaseInfo, !text.isEmpty {
                if !(item.imdbRating ?? "").isEmpty { Text(verbatim: "·") }
                Text(text)
            }
        }
        .font(infoFont)
        .foregroundStyle(.white)
        .lineLimit(1)
    }

    var body: some View {
        AsyncImage(url: imageURL) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            RoundedRectangle(cornerRadius: radius)
                .fill(Color.white.opacity(0.08))
                .overlay(
                    Text(item.name)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white)
                        .padding(12)
                )
        }
        .frame(width: cardWidth, height: size?.height ?? cardHeight)
        .overlay(alignment: .bottom) {
            VStack(alignment: isWide ? .leading : .center, spacing: 6) {
                if isWide {
                    Text(item.name)
                        .font(.title3.weight(.heavy))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                }
                infoLine
            }
            .padding(.horizontal, isWide ? 24 : 10)
            .padding(.bottom, 16)
            .padding(.top, 60)
            .frame(width: cardWidth, alignment: isWide ? .leading : .center)
            .background(LinearGradient(colors: [.clear, .black.opacity(0.85)],
                                       startPoint: .top, endPoint: .bottom))
        }
        .clipShape(RoundedRectangle(cornerRadius: radius))
        .overlay(alignment: .top) {
            if let badge {
                Text(badge)
                    .font(.caption2.bold())
                    .foregroundStyle(.yellow)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 8))
                    .padding(10)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: radius)
                .stroke(isFocused ? Color.white : Color.white.opacity(0.08), lineWidth: isFocused ? 3 : 1)
        )
        .shadow(color: .white.opacity(isFocused ? 0.35 : 0), radius: 24)
        .scaleEffect(isFocused && !expands ? 1.06 : 1.0)
        .animation(.easeInOut(duration: 0.3), value: isFocused)
    }
}

struct SearchView: View {
    @ObservedObject var cinemeta: CinemetaService
    @EnvironmentObject var hubStore: MediaHubStore
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("minImdbRating") private var minImdbRating: Double = 0.0
    @AppStorage("hideAnime") private var hideAnime: Bool = false
    @AppStorage("hideIndianCinema") private var hideIndianCinema: Bool = false
    @AppStorage("hideTalkNewsReality") private var hideTalkNewsReality: Bool = false
    @AppStorage("hiddenLanguages") private var hiddenLanguagesRaw: String = ""
    @State private var query = ""
    @State private var results: [MediaItem] = []
    @State private var isSearching = false

    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }
    private let bgColor = Color(hex: "#0B1017")

    private var columns: [GridItem] {
        #if os(tvOS)
        [GridItem(.adaptive(minimum: 290), spacing: 40)]
        #else
        [GridItem(.adaptive(minimum: 120), spacing: 14)]
        #endif
    }

    private var filteredResults: [MediaItem] {
        MediaFilterHelper.apply(
            to: results,
            isKidsProfile: hubStore.activeProfile.isKids,
            minImdbRating: minImdbRating,
            hideAnime: hideAnime,
            hideIndianCinema: hideIndianCinema,
            hideTalkNewsReality: hideTalkNewsReality,
            hiddenLanguagesRaw: hiddenLanguagesRaw
        )
    }

    var body: some View {
        ZStack {
            bgColor.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if isSearching {
                        ProgressView("Zoeken...")
                            .tint(theme.accent)
                            .frame(maxWidth: .infinity, minHeight: 160)
                    } else if filteredResults.isEmpty && !query.isEmpty {
                        Text("Geen resultaten voor \"\(query)\"")
                            .foregroundStyle(.secondary)
                            .padding(40)
                    } else if filteredResults.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 36))
                                .foregroundStyle(theme.accent)
                            Text(tr("Zoek films en series"))
                                .font(.headline)
                                .foregroundStyle(.white)
                        }
                        .frame(maxWidth: .infinity, minHeight: 260)
                    } else {
                        LazyVGrid(columns: columns, spacing: 32) {
                            ForEach(filteredResults) { item in
                                MHPosterLink(item: item, cinemeta: cinemeta)
                            }
                        }
                        .padding(40)
                    }
                }
            }
        }
        .navigationTitle(tr("Search"))
        .searchable(text: $query, prompt: tr("Films of series zoeken..."))
        .onSubmit(of: .search) {
            runSearch()
        }
        .onChange(of: query) { _, newValue in
            if newValue.isEmpty { results = [] }
        }
    }

    private func runSearch() {
        isSearching = true
        Task {
            results = await cinemeta.search(query: query)
            isSearching = false
        }
    }
}

struct BrowseView: View {
    @ObservedObject var cinemeta: CinemetaService
    @EnvironmentObject var hubStore: MediaHubStore

    private var items: [MediaItem] {
        MediaFilterHelper.apply(
            to: cinemeta.movies + cinemeta.series,
            isKidsProfile: hubStore.activeProfile.isKids,
            minImdbRating: 0, hideAnime: false, hideIndianCinema: false,
            hideTalkNewsReality: false, hiddenLanguagesRaw: ""
        )
    }

    private var columns: [GridItem] {
        #if os(tvOS)
        [GridItem(.adaptive(minimum: 290), spacing: 40)]
        #else
        [GridItem(.adaptive(minimum: 140), spacing: 14)]
        #endif
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 40) {
                ForEach(items) { item in
                    MHPosterLink(item: item, cinemeta: cinemeta)
                }
            }
            .padding(40)
        }
        .background(MHTabBackground())
    }
}

struct MyListView: View {
    @ObservedObject var cinemeta: CinemetaService
    @EnvironmentObject var hubStore: MediaHubStore
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue

    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }
    private let bgColor = Color(hex: "#0B1017")

    private var columns: [GridItem] {
        #if os(tvOS)
        [GridItem(.adaptive(minimum: 290), spacing: 40)]
        #else
        [GridItem(.adaptive(minimum: 120), spacing: 14)]
        #endif
    }

    var body: some View {
        ZStack {
            MHTabBackground()

            ScrollView {
                if hubStore.myList.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "bookmark")
                            .font(.system(size: 36))
                            .foregroundStyle(theme.accent)
                        Text(tr("Je lijst is nog leeg"))
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text(tr("Tik op + My List bij een film of serie om hem hier op te slaan."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    .frame(maxWidth: .infinity, minHeight: 320)
                } else {
                    LazyVGrid(columns: columns, spacing: 32) {
                        ForEach(hubStore.myList) { item in
                            MHPosterLink(item: item, cinemeta: cinemeta)
                        }
                    }
                    .padding(40)
                }
            }
        }
        .navigationTitle(tr("My List"))
    }
}

struct MHBundleImage: View {
    let name: String

    var body: some View {
        if let uiImage = UIImage(named: name) {
            Image(uiImage: uiImage)
                .resizable()
        } else if let path = Bundle.main.path(forResource: name, ofType: "png"),
                  let uiImage = UIImage(contentsOfFile: path) {
            Image(uiImage: uiImage)
                .resizable()
        } else {
            Text(tr("MEDIAHUB"))
                .font(.headline.weight(.black))
                .tracking(2)
                .foregroundStyle(.white)
        }
    }
}

/// Grote kaart voor wat je het laatst keek.
private struct MHResumeCard: View {
    let item: MediaItem
    let cinemeta: CinemetaService

    var body: some View {
        NavigationLink {
            MediaDetailView(item: item, cinemeta: cinemeta)
        } label: {
            ZStack(alignment: .bottomLeading) {
                AsyncImage(url: URL(string: item.background ?? item.poster ?? "")) { $0.resizable().scaledToFill() }
                    placeholder: { Color.white.opacity(0.1) }
                    .frame(width: width, height: width * 0.4)
                    .clipped()
                LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .center, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 4) {
                    Text(tr("Continue watching").uppercased()).font(.caption2.weight(.heavy)).opacity(0.7)
                    Label(item.name, systemImage: "play.fill").font(.title3.bold()).lineLimit(1)
                }
                .foregroundStyle(.white)
                .padding(30)
            }
            .frame(width: width, height: width * 0.4)
            .clipShape(RoundedRectangle(cornerRadius: 24))
        }
        #if os(tvOS)
        .buttonStyle(.card)
        .padding(.horizontal, 80)
        #else
        .buttonStyle(.plain)
        #endif
    }

    private var width: CGFloat {
        #if os(tvOS)
        900
        #else
        340
        #endif
    }
}

/// Foutmelding met een knop om het nog eens te proberen.
struct MHRetryView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Label(tr(message), systemImage: "wifi.exclamationmark")
                .font(.headline)
            Text(tr("Check your internet connection."))
                .font(.caption)
                .opacity(0.7)
            Button(tr("Try again"), action: retry)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(30)
    }
}

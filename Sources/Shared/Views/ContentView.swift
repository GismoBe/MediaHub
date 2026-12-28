import SwiftUI

struct ContentView: View {
    @StateObject private var cinemeta = CinemetaService()
    @StateObject private var sourcesStore = StreamingSourcesStore()
    @StateObject private var hubStore = MediaHubStore()
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("autoSelectDefaultProfile") private var autoSelectDefault: Bool = false
    @AppStorage("defaultProfileId") private var defaultProfileId: String = ""
    @State private var didSelectProfile = false

    private var theme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .mediaHub
    }

    var body: some View {
        Group {
            if !didSelectProfile && !autoSelectDefault {
                ProfilePickerView {
                    withAnimation(.easeInOut) {
                        didSelectProfile = true
                    }
                }
            } else {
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
                .onAppear {
                    if autoSelectDefault,
                       !defaultProfileId.isEmpty,
                       hubStore.profiles.contains(where: { $0.id == defaultProfileId }) {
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
}

/// Centrale filter-helper zodat Home en Search precies dezelfde Preferences gebruiken.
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

    private let bannerTimer = Timer.publish(every: 6, on: .main, in: .common).autoconnect()

    private var theme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .mediaHub
    }

    private var heroHeight: CGFloat {
        #if os(tvOS)
        480
        #else
        360
        #endif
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
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                if cinemeta.isLoading {
                    ProgressView("Laden...")
                        .frame(maxWidth: .infinity, minHeight: 300)
                } else {
                    if !heroItems.isEmpty {
                        #if os(tvOS)
                        let safeIndex = min(heroIndex, heroItems.count - 1)
                        HeroBannerView(item: heroItems[safeIndex], cinemeta: cinemeta, theme: theme, height: heroHeight)
                            .id(heroItems[safeIndex].id)
                            .transition(.opacity)
                            .onReceive(bannerTimer) { _ in
                                guard rotateHomeBanner, heroItems.count > 1 else { return }
                                withAnimation(.easeInOut(duration: 0.45)) {
                                    heroIndex = (heroIndex + 1) % heroItems.count
                                }
                            }
                        #else
                        TabView(selection: $heroIndex) {
                            ForEach(Array(heroItems.enumerated()), id: \.element.id) { idx, item in
                                HeroBannerView(item: item, cinemeta: cinemeta, theme: theme, height: heroHeight)
                                    .tag(idx)
                            }
                        }
                        .tabViewStyle(.page(indexDisplayMode: .automatic))
                        .frame(height: heroHeight)
                        .onReceive(bannerTimer) { _ in
                            guard rotateHomeBanner, heroItems.count > 1 else { return }
                            withAnimation(.easeInOut(duration: 0.45)) {
                                heroIndex = (heroIndex + 1) % heroItems.count
                            }
                        }
                        #endif
                    }

                    if !hubStore.continueWatching.isEmpty {
                        PosterRow(
                            title: "Continue Watching",
                            items: hubStore.continueWatching,
                            cinemeta: cinemeta
                        )
                    }

                    ForEach(hubStore.homeRows.filter { $0.isEnabled }) { row in
                        let items = applyFilters(itemsForRow(row.id))
                        if !items.isEmpty {
                            PosterRow(title: row.title, items: items, cinemeta: cinemeta)
                        }
                    }
                }
            }
            .padding(.bottom, 40)
        }
        .background(Color(hex: "#0A0F14").ignoresSafeArea())
        #if !os(tvOS)
        .navigationTitle("MediaHub")
        .navigationBarTitleDisplayMode(.inline)
        #endif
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
            .overlay(
                LinearGradient(
                    colors: [.clear, Color(hex: "#0A0F14").opacity(0.6), Color(hex: "#0A0F14")],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            VStack(alignment: .leading, spacing: 12) {
                Text(item.name)
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)
                    .lineLimit(2)

                HStack(spacing: 12) {
                    if let rating = item.imdbRating, !rating.isEmpty {
                        Label(rating, systemImage: "star.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(.yellow)
                    }
                    if let year = item.releaseInfo, !year.isEmpty {
                        Text(year)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    Text(item.type.uppercased())
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.2))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }

                if let desc = item.description, !desc.isEmpty {
                    Text(desc)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.82))
                        .lineLimit(2)
                        .frame(maxWidth: 760, alignment: .leading)
                }

                HStack(spacing: 16) {
                    NavigationLink {
                        MediaDetailView(item: item, cinemeta: cinemeta)
                    } label: {
                        Label("Details", systemImage: "play.fill")
                            .font(.subheadline.bold())
                            .padding(.horizontal, 22)
                            .padding(.vertical, 12)
                            .background(theme.accent)
                            .foregroundStyle(.black)
                            .clipShape(Capsule())
                    }
                    #if os(tvOS)
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accent)
                    #else
                    .buttonStyle(.plain)
                    #endif

                    Button {
                        hubStore.toggleMyList(item)
                    } label: {
                        Label(
                            hubStore.isInMyList(item) ? "In My List" : "My List",
                            systemImage: hubStore.isInMyList(item) ? "checkmark" : "plus"
                        )
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(Color.white.opacity(0.16))
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                    }
                    #if os(tvOS)
                    .buttonStyle(.bordered)
                    #else
                    .buttonStyle(.plain)
                    #endif

                    if playTrailers, let tURL = trailerURL {
                        Button {
                            openURL(tURL)
                        } label: {
                            Label("Trailer", systemImage: "film")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 18)
                                .padding(.vertical, 12)
                                .background(Color.white.opacity(0.16))
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                        #if os(tvOS)
                        .buttonStyle(.bordered)
                        #else
                        .buttonStyle(.plain)
                        #endif
                    }
                }
                .padding(.top, 6)
            }
            .padding(.horizontal, 36)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
    }
}

struct PosterRow: View {
    let title: String
    let items: [MediaItem]
    @ObservedObject var cinemeta: CinemetaService

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.title3.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 36)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 22) {
                    ForEach(items) { item in
                        NavigationLink {
                            MediaDetailView(item: item, cinemeta: cinemeta)
                        } label: {
                            PosterCard(item: item)
                        }
                        #if os(tvOS)
                        .buttonStyle(.card)
                        #else
                        .buttonStyle(.plain)
                        #endif
                    }
                }
                .padding(.horizontal, 36)
                .padding(.vertical, 16)
            }
        }
    }
}

struct PosterCard: View {
    let item: MediaItem

    private var cardWidth: CGFloat {
        #if os(tvOS)
        190
        #else
        140
        #endif
    }

    private var cardHeight: CGFloat {
        #if os(tvOS)
        285
        #else
        210
        #endif
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                AsyncImage(url: URL(string: item.poster ?? "")) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.white.opacity(0.08))
                        .overlay(ProgressView())
                }
                .frame(width: cardWidth, height: cardHeight)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                if let rating = item.imdbRating, !rating.isEmpty {
                    HStack(spacing: 3) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.yellow)
                        Text(rating)
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(.black.opacity(0.75))
                    .clipShape(Capsule())
                    .padding(8)
                }
            }

            Text(item.name)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .frame(width: cardWidth, alignment: .leading)
                .foregroundStyle(.white)

            if let year = item.releaseInfo, !year.isEmpty {
                Text(year)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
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

    private var columns: [GridItem] {
        #if os(tvOS)
        [GridItem(.adaptive(minimum: 190), spacing: 28)]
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
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if isSearching {
                    ProgressView("Zoeken...")
                        .frame(maxWidth: .infinity, minHeight: 160)
                } else if filteredResults.isEmpty && !query.isEmpty {
                    Text("Geen resultaten voor \"\(query)\"")
                        .foregroundStyle(.secondary)
                        .padding()
                } else if filteredResults.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 36))
                            .foregroundStyle(theme.accent)
                        Text("Zoek films en series")
                            .font(.headline)
                            .foregroundStyle(.white)
                    }
                    .frame(maxWidth: .infinity, minHeight: 260)
                } else {
                    LazyVGrid(columns: columns, spacing: 28) {
                        ForEach(filteredResults) { item in
                            NavigationLink {
                                MediaDetailView(item: item, cinemeta: cinemeta)
                            } label: {
                                PosterCard(item: item)
                            }
                            #if os(tvOS)
                            .buttonStyle(.card)
                            #else
                            .buttonStyle(.plain)
                            #endif
                        }
                    }
                    .padding(36)
                }
            }
        }
        .background(Color(hex: "#0A0F14").ignoresSafeArea())
        .navigationTitle("Search")
        .searchable(text: $query, prompt: "Films of series zoeken...")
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

struct MyListView: View {
    @ObservedObject var cinemeta: CinemetaService
    @EnvironmentObject var hubStore: MediaHubStore
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue

    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    private var columns: [GridItem] {
        #if os(tvOS)
        [GridItem(.adaptive(minimum: 190), spacing: 28)]
        #else
        [GridItem(.adaptive(minimum: 120), spacing: 14)]
        #endif
    }

    var body: some View {
        ScrollView {
            if hubStore.myList.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "bookmark")
                        .font(.system(size: 36))
                        .foregroundStyle(theme.accent)
                    Text("Je lijst is nog leeg")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("Tik op + My List bij een film of serie om hem hier op te slaan.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                .frame(maxWidth: .infinity, minHeight: 320)
            } else {
                LazyVGrid(columns: columns, spacing: 28) {
                    ForEach(hubStore.myList) { item in
                        NavigationLink {
                            MediaDetailView(item: item, cinemeta: cinemeta)
                        } label: {
                            PosterCard(item: item)
                        }
                        #if os(tvOS)
                        .buttonStyle(.card)
                        #else
                        .buttonStyle(.plain)
                        #endif
                    }
                }
                .padding(36)
            }
        }
        .background(Color(hex: "#0A0F14").ignoresSafeArea())
        .navigationTitle("My List")
    }
}

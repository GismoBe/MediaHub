import SwiftUI

struct ContentView: View {
    @StateObject private var cinemeta = CinemetaService()
    @StateObject private var sourcesStore = StreamingSourcesStore()
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue

    private var theme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .mediaHub
    }

    var body: some View {
        TabView {
            NavigationStack {
                DiscoverView(cinemeta: cinemeta)
            }
            .tabItem {
                Label("Home", systemImage: "house")
            }

            NavigationStack {
                SearchPlaceholderView()
            }
            .tabItem {
                Label("Search", systemImage: "magnifyingglass")
            }

            NavigationStack {
                MyListPlaceholderView()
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
        .tint(theme.accent)
        .environmentObject(sourcesStore)
        .preferredColorScheme(.dark)
        .task {
            await cinemeta.loadCatalogs()
        }
    }
}

struct DiscoverView: View {
    @ObservedObject var cinemeta: CinemetaService
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue

    private var theme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .mediaHub
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                if cinemeta.isLoading {
                    ProgressView("Posters laden...")
                        .frame(maxWidth: .infinity, minHeight: 200)
                } else {
                    PosterRow(title: "Populaire Films", items: cinemeta.movies, cinemeta: cinemeta)
                    PosterRow(title: "Populaire Series", items: cinemeta.series, cinemeta: cinemeta)
                }
            }
            .padding(.vertical)
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("MediaHub")
    }
}

struct PosterRow: View {
    let title: String
    let items: [MediaItem]
    @ObservedObject var cinemeta: CinemetaService

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title2.bold())
                .padding(.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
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
                .padding(.horizontal)
            }
        }
    }
}

struct PosterCard: View {
    let item: MediaItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                AsyncImage(url: URL(string: item.poster ?? "")) { image in
                    image
                        .resizable()
                        .scaledToFill()
                } placeholder: {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.white.opacity(0.1))
                        .overlay(ProgressView())
                }
                .frame(width: 150, height: 225)
                .clipShape(RoundedRectangle(cornerRadius: 10))

                if let rating = item.imdbRating, !rating.isEmpty {
                    HStack(spacing: 3) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(.yellow)
                        Text(rating)
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(.black.opacity(0.75))
                    .clipShape(Capsule())
                    .padding(6)
                }
            }

            Text(item.name)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .frame(width: 150, alignment: .leading)
                .foregroundStyle(.white)
        }
    }
}

struct SearchPlaceholderView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 40))
                .foregroundStyle(theme.accent)
            Text("Search")
                .font(.title3.bold())
                .foregroundStyle(.white)
            Text("Wordt in Stap 2 gekoppeld aan Cinemeta.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Search")
    }
}

struct MyListPlaceholderView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "bookmark")
                .font(.system(size: 40))
                .foregroundStyle(theme.accent)
            Text("My List")
                .font(.title3.bold())
                .foregroundStyle(.white)
            Text("Opgeslagen films en series komen hier in Stap 2.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("My List")
    }
}

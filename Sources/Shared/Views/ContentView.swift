import SwiftUI

struct ContentView: View {
    @StateObject private var cinemeta = CinemetaService()
    @StateObject private var sourcesStore = StreamingSourcesStore()

    var body: some View {
        TabView {
            NavigationStack {
                DiscoverView(cinemeta: cinemeta)
            }
            .tabItem {
                Label("Discover", systemImage: "film")
            }

            NavigationStack {
                StreamingSourcesView()
            }
            .tabItem {
                Label("Sources", systemImage: "server.rack")
            }

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label("Settings", systemImage: "gearshape")
            }
        }
        .environmentObject(sourcesStore)
        .preferredColorScheme(.dark)
        .task {
            await cinemeta.loadCatalogs()
        }
    }
}

struct DiscoverView: View {
    @ObservedObject var cinemeta: CinemetaService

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

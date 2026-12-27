import Foundation

struct MediaItem: Identifiable, Decodable {
    let id: String
    let name: String
    let type: String
    let poster: String?
    let description: String?
    let releaseInfo: String?
}

struct CinemetaResponse: Decodable {
    let metas: [MediaItem]
}

@MainActor
class CinemetaService: ObservableObject {
    @Published var movies: [MediaItem] = []
    @Published var series: [MediaItem] = []
    @Published var isLoading = false

    func loadCatalogs() async {
        isLoading = true
        defer { isLoading = false }

        async let fetchedMovies = fetchCatalog(type: "movie")
        async let fetchedSeries = fetchCatalog(type: "series")

        self.movies = await fetchedMovies
        self.series = await fetchedSeries
    }

    private func fetchCatalog(type: String) async -> [MediaItem] {
        guard let url = URL(string: "https://v3-cinemeta.strem.io/catalog/\(type)/top.json") else {
            return []
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let decoded = try JSONDecoder().decode(CinemetaResponse.self, from: data)
            return Array(decoded.metas.prefix(20))
        } catch {
            print("Cinemeta error (\(type)): \(error)")
            return []
        }
    }
}

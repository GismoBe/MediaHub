import Foundation

struct MediaItem: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let type: String
    let poster: String?
    let background: String?
    let description: String?
    let releaseInfo: String?
    let imdbRating: String?
    let genres: [String]?
    let runtime: String?
}

struct CinemetaResponse: Decodable {
    let metas: [MediaItem]
}

struct CinemetaDetailResponse: Decodable {
    let meta: MediaItem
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

    func fetchDetail(type: String, id: String) async -> MediaItem? {
        guard let url = URL(string: "https://v3-cinemeta.strem.io/meta/\(type)/\(id).json") else {
            return nil
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let decoded = try JSONDecoder().decode(CinemetaDetailResponse.self, from: data)
            return decoded.meta
        } catch {
            print("Cinemeta detail error: \(error)")
            return nil
        }
    }

    func search(query: String) async -> [MediaItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            return []
        }

        async let movieResults = fetchSearch(type: "movie", encodedQuery: encoded)
        async let seriesResults = fetchSearch(type: "series", encodedQuery: encoded)

        let combined = await (movieResults + seriesResults)
        return combined
    }

    private func fetchSearch(type: String, encodedQuery: String) async -> [MediaItem] {
        guard let url = URL(string: "https://v3-cinemeta.strem.io/catalog/\(type)/top/search=\(encodedQuery).json") else {
            return []
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let decoded = try JSONDecoder().decode(CinemetaResponse.self, from: data)
            return Array(decoded.metas.prefix(15))
        } catch {
            return []
        }
    }
}

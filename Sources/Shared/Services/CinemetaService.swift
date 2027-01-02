import Foundation

struct CinemetaEpisode: Identifiable, Codable, Hashable {
    let id: String
    let title: String?
    let name: String?
    let season: Int?
    let episode: Int?
    let released: String?
    let overview: String?
    let thumbnail: String?

    var displayTitle: String {
        if let t = title ?? name, !t.isEmpty { return t }
        if let ep = episode { return "Aflevering \(ep)" }
        return "Aflevering"
    }

    var formattedDate: String? {
        guard let raw = released, !raw.isEmpty else { return nil }
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd"
        guard let date = parser.date(from: String(raw.prefix(10))) else { return nil }
        return date.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "nl_BE")))
    }
}

struct TrailerInfo: Codable, Hashable {
    let source: String?
    let type: String?
}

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
    let cast: [String]?
    let videos: [CinemetaEpisode]?
    let trailers: [TrailerInfo]?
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
    @Published var loadFailed = false

    func loadCatalogs() async {
        isLoading = true
        defer { isLoading = false }

        async let fetchedMovies = fetchCatalog(type: "movie")
        async let fetchedSeries = fetchCatalog(type: "series")

        let newMovies = await fetchedMovies
        let newSeries = await fetchedSeries
        // Bij een fout blijft staan wat er al was
        if let newMovies { movies = newMovies }
        if let newSeries { series = newSeries }
        loadFailed = newMovies == nil || newSeries == nil
    }

    private func fetchCatalog(type: String) async -> [MediaItem]? {
        guard let first = await catalogPage(type: type, skip: 0) else { return nil }
        let more = await catalogPage(type: type, skip: first.count) ?? []
        var seen = Set<String>()
        return (first + more).filter { seen.insert($0.id).inserted }
    }

    private func catalogPage(type: String, skip: Int) async -> [MediaItem]? {
        let page = skip > 0 ? "/skip=\(skip)" : ""
        guard let url = URL(string: "https://v3-cinemeta.strem.io/catalog/\(type)/top\(page).json") else {
            return nil
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let decoded = try JSONDecoder().decode(CinemetaResponse.self, from: data)
            return decoded.metas
        } catch {
            print("Cinemeta error (\(type)): \(error)")
            return nil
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

        return await (movieResults + seriesResults)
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

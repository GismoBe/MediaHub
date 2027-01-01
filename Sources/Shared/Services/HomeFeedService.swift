import Foundation

/// Levert de rijen "Coming Soon" en "Because you watched" via TMDB.
@MainActor
enum HomeFeedService {
    private struct Page: Decodable { let results: [Movie] }
    private struct Movie: Decodable {
        let id: Int
        let title: String?
        let name: String?
        let poster_path: String?
        let backdrop_path: String?
        let overview: String?
        let release_date: String?
        let first_air_date: String?
        let vote_average: Double?
        let genre_ids: [Int]?
    }
    private struct Find: Decodable {
        let movie_results: [Movie]
        let tv_results: [Movie]
    }
    private static let genreNames: [Int: String] = [
        28: "Action", 12: "Adventure", 16: "Animation", 35: "Comedy", 80: "Crime", 99: "Documentary",
        18: "Drama", 10751: "Family", 14: "Fantasy", 36: "History", 27: "Horror", 10402: "Music",
        9648: "Mystery", 10749: "Romance", 878: "Sci-Fi", 53: "Thriller", 10752: "War", 37: "Western",
        10759: "Action", 10765: "Sci-Fi"
    ]

    private struct External: Decodable { let imdb_id: String? }

    private static func get<T: Decodable>(_ path: String, _ query: [String: String] = [:]) async -> T? {
        var parts = URLComponents(string: "https://api.themoviedb.org/3/" + path)
        var all = query
        all["api_key"] = TMDBService.apiKey
        all["language"] = TMDBService.language
        parts?.queryItems = all.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = parts?.url,
              let (data, _) = try? await URLSession.shared.data(from: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static let dayFormat: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static func mediaItem(_ m: Movie, type: String) async -> MediaItem {
        let kind = type == "series" ? "tv" : "movie"
        let ext: External? = await get("\(kind)/\(m.id)/external_ids")
        let date = m.release_date ?? m.first_air_date ?? ""
        let score = m.vote_average ?? 0
        return MediaItem(
            id: ext?.imdb_id ?? "tmdb:\(m.id)",
            name: m.title ?? m.name ?? "",
            type: type,
            poster: m.poster_path.map { "https://image.tmdb.org/t/p/w500" + $0 },
            background: m.backdrop_path.map { "https://image.tmdb.org/t/p/w1280" + $0 },
            description: m.overview,
            releaseInfo: String(date.prefix(4)),
            imdbRating: score > 0 ? String(format: "%.1f", score) : nil,
            genres: m.genre_ids?.compactMap { genreNames[$0] }, runtime: nil, cast: nil, videos: nil, trailers: nil
        )
    }

    /// Haalt alle titels tegelijk op en bewaart de volgorde.
    private static func mediaItems(_ movies: [Movie], type: String) async -> [MediaItem] {
        await withTaskGroup(of: (Int, MediaItem).self) { group in
            for (index, movie) in movies.enumerated() {
                group.addTask { (index, await mediaItem(movie, type: type)) }
            }
            var found: [(Int, MediaItem)] = []
            for await result in group { found.append(result) }
            return found.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }

    /// Films die binnenkort in de bioscoop komen, op datum, met een label per id.
    static func comingSoon() async -> (items: [MediaItem], badges: [String: String]) {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        let page: Page? = await get("discover/movie", [
            "region": Locale.current.region?.identifier ?? "BE",
            "with_release_type": "2|3",
            "release_date.gte": dayFormat.string(from: tomorrow),
            "sort_by": "popularity.desc"
        ])
        let soon = (page?.results ?? []).prefix(15)
            .sorted { ($0.release_date ?? "") < ($1.release_date ?? "") }

        let items = await mediaItems(soon, type: "movie")
        var badges: [String: String] = [:]
        for (movie, item) in zip(soon, items) {
            if let raw = movie.release_date, let date = dayFormat.date(from: raw) {
                let when = Calendar.current.isDateInTomorrow(date)
                    ? "tomorrow"
                    : date.formatted(.dateTime.day().month(.abbreviated))
                badges[item.id] = "In cinemas • " + when
            }
        }
        return (items, badges)
    }

    static func recommendations(for watched: MediaItem) async -> [MediaItem] {
        let isSeries = watched.type == "series"
        var tmdbId: Int?
        if watched.id.hasPrefix("tmdb:") {
            tmdbId = Int(watched.id.dropFirst(5))
        } else {
            let found: Find? = await get("find/\(watched.id)", ["external_source": "imdb_id"])
            tmdbId = isSeries ? found?.tv_results.first?.id : found?.movie_results.first?.id
        }
        guard let tmdbId else { return [] }
        let page: Page? = await get("\(isSeries ? "tv" : "movie")/\(tmdbId)/recommendations")
        return await mediaItems(Array((page?.results ?? []).prefix(15)), type: watched.type)
    }
}

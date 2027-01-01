import Foundation

struct TMDBCastMember: Identifiable, Hashable {
    let id: Int
    let name: String
    let character: String
    let profileURL: URL?
}

@MainActor
enum TMDBService {
    /// Zet je eigen TMDB v3 API-key hier neer (of sla hem op in UserDefaults onder "mh_tmdbApiKey").
    static var apiKey: String {
        let saved = UserDefaults.standard.string(forKey: "mh_tmdbApiKey")?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return saved.isEmpty ? "b917ded78406cd200e0ddfb67c80daa6" : saved
    }

    /// Taal voor TMDB-teksten, volgens de taalkeuze in Instellingen.
    static var language: String {
        UserDefaults.standard.string(forKey: "appLanguage") == "en" ? "en-US" : "nl-NL"
    }

    /// Beschrijving in de gekozen taal, leeg als TMDB er geen heeft.
    static func fetchOverview(imdbId: String, type: String) async -> String {
        let series = type == "series"
        let base = "https://api.themoviedb.org/3/"
        var number = imdbId.hasPrefix("tmdb:") ? Int(imdbId.dropFirst(5)) : nil
        if number == nil, imdbId.hasPrefix("tt") {
            let found = await MediaServerService.json("\(base)find/\(imdbId)?external_source=imdb_id&api_key=\(apiKey)") as? [String: Any]
            let list = found?[series ? "tv_results" : "movie_results"] as? [[String: Any]]
            number = list?.first?["id"] as? Int
        }
        guard let number else { return "" }
        let d = await MediaServerService.json("\(base)\(series ? "tv" : "movie")/\(number)?language=\(language)&api_key=\(apiKey)") as? [String: Any]
        return d?["overview"] as? String ?? ""
    }

    /// Maximaal 6 achtergrondfoto's zonder tekst.
    static func fetchBackdrops(imdbId: String, type: String) async -> [String] {
        let series = type == "series"
        let base = "https://api.themoviedb.org/3/"
        var number = imdbId.hasPrefix("tmdb:") ? Int(imdbId.dropFirst(5)) : nil
        if number == nil, imdbId.hasPrefix("tt") {
            let found = await MediaServerService.json("\(base)find/\(imdbId)?external_source=imdb_id&api_key=\(apiKey)") as? [String: Any]
            let list = found?[series ? "tv_results" : "movie_results"] as? [[String: Any]]
            number = list?.first?["id"] as? Int
        }
        guard let number else { return [] }
        let d = await MediaServerService.json("\(base)\(series ? "tv" : "movie")/\(number)/images?include_image_language=null&api_key=\(apiKey)") as? [String: Any]
        let list = d?["backdrops"] as? [[String: Any]] ?? []
        return list.prefix(6).compactMap { ($0["file_path"] as? String).map { "https://image.tmdb.org/t/p/original\($0)" } }
    }

    /// YouTube-sleutel van de trailer (Nederlands of Engels), leeg als er geen is.
    static func fetchTrailer(imdbId: String, type: String) async -> String {
        guard imdbId.hasPrefix("tt") else { return "" }
        let base = "https://api.themoviedb.org/3/"
        let series = type == "series"
        let found = await MediaServerService.json("\(base)find/\(imdbId)?external_source=imdb_id&api_key=\(apiKey)") as? [String: Any]
        let list = found?[series ? "tv_results" : "movie_results"] as? [[String: Any]]
        guard let id = list?.first?["id"] as? Int else { return "" }
        let url = "\(base)\(series ? "tv" : "movie")/\(id)/videos?include_video_language=nl,en,null&api_key=\(apiKey)"
        let data = await MediaServerService.json(url) as? [String: Any]
        let videos = (data?["results"] as? [[String: Any]] ?? []).filter { $0["site"] as? String == "YouTube" }
        let best = videos.first { $0["type"] as? String == "Trailer" }
            ?? videos.first { $0["type"] as? String == "Teaser" }
        return best?["key"] as? String ?? ""
    }

    /// nil betekent dat laden mislukte; een lege lijst dat er geen cast bekend is.
    static func fetchCast(imdbId: String, type: String) async -> [TMDBCastMember]? {
        guard !apiKey.isEmpty, imdbId.hasPrefix("tt") else { return [] }

        // 1. Vind TMDB-ID via IMDb-ID
        guard let findURL = URL(string: "https://api.themoviedb.org/3/find/\(imdbId)?api_key=\(apiKey)&external_source=imdb_id") else {
            return []
        }

        do {
            let (findData, findResponse) = try await URLSession.shared.data(from: findURL)
            guard (findResponse as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            let findDecoded = try JSONDecoder().decode(TMDBFindResponse.self, from: findData)

            let tmdbId: Int?
            let endpointType: String
            if type == "series" {
                tmdbId = findDecoded.tvResults?.first?.id
                endpointType = "tv"
            } else {
                tmdbId = findDecoded.movieResults?.first?.id
                endpointType = "movie"
            }

            guard let id = tmdbId,
                  let creditsURL = URL(string: "https://api.themoviedb.org/3/\(endpointType)/\(id)/credits?api_key=\(apiKey)") else {
                return []
            }

            // 2. Haal cast + foto's + rolnaam op
            let (creditsData, creditsResponse) = try await URLSession.shared.data(from: creditsURL)
            guard (creditsResponse as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            let creditsDecoded = try JSONDecoder().decode(TMDBCreditsResponse.self, from: creditsData)

            return (creditsDecoded.cast ?? []).prefix(15).map { member in
                let photoURL: URL?
                if let path = member.profilePath, !path.isEmpty {
                    photoURL = URL(string: "https://image.tmdb.org/t/p/w185\(path)")
                } else {
                    photoURL = nil
                }
                return TMDBCastMember(
                    id: member.id,
                    name: member.name,
                    character: member.character ?? "",
                    profileURL: photoURL
                )
            }
        } catch {
            print("TMDB error: \(error.localizedDescription)")
            return nil
        }
    }

    private struct TMDBFindResponse: Decodable {
        let movieResults: [TMDBIdItem]?
        let tvResults: [TMDBIdItem]?

        enum CodingKeys: String, CodingKey {
            case movieResults = "movie_results"
            case tvResults = "tv_results"
        }
    }

    private struct TMDBIdItem: Decodable {
        let id: Int
    }

    private struct TMDBCreditsResponse: Decodable {
        let cast: [TMDBRawCast]?
    }

    private struct TMDBRawCast: Decodable {
        let id: Int
        let name: String
        let character: String?
        let profilePath: String?

        enum CodingKeys: String, CodingKey {
            case id, name, character
            case profilePath = "profile_path"
        }
    }
}

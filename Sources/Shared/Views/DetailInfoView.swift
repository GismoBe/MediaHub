import SwiftUI

/// Extra filminformatie: TMDB voor tagline en regie, MDBList voor scores, OMDb voor prijzen.
struct MovieInfo {
    var tagline = ""
    var overview = ""
    var certification = ""
    var director = ""
    var tmdbScore = ""
    var runtime = ""
    var imdb = ""
    var scores: [String] = []
    var awards = ""

    @MainActor
    static func load(id: String, isSeries: Bool) async -> MovieInfo {
        var info = MovieInfo()
        guard id.hasPrefix("tt") else { return info }
        let kind = isSeries ? "tv" : "movie"
        let tmdb = "https://api.themoviedb.org/3/"
        let key = "api_key=\(TMDBService.apiKey)"

        let found = await MediaServerService.json("\(tmdb)find/\(id)?external_source=imdb_id&\(key)") as? [String: Any]
        let list = found?[isSeries ? "tv_results" : "movie_results"] as? [[String: Any]]
        if let number = list?.first?["id"] as? Int {
            let extra = isSeries ? "credits,content_ratings" : "credits,release_dates"
            let d = await MediaServerService.json("\(tmdb)\(kind)/\(number)?append_to_response=\(extra)&language=\(TMDBService.language)&\(key)") as? [String: Any]
            info.tagline = d?["tagline"] as? String ?? ""
            info.overview = d?["overview"] as? String ?? ""
            if let v = d?["vote_average"] as? Double, v > 0 { info.tmdbScore = String(format: "%.1f", v) }
            if let m = d?["runtime"] as? Int, m > 0 { info.runtime = m >= 60 ? "\(m / 60)h \(m % 60)m" : "\(m)m" }
            if isSeries {
                let creators = d?["created_by"] as? [[String: Any]] ?? []
                info.director = creators.compactMap { $0["name"] as? String }.joined(separator: ", ")
                let ratings = (d?["content_ratings"] as? [String: Any])?["results"] as? [[String: Any]] ?? []
                info.certification = ratings.first { $0["iso_3166_1"] as? String == "US" }?["rating"] as? String ?? ""
            } else {
                let crew = (d?["credits"] as? [String: Any])?["crew"] as? [[String: Any]] ?? []
                info.director = crew.filter { $0["job"] as? String == "Director" }
                    .compactMap { $0["name"] as? String }.joined(separator: ", ")
                let dates = (d?["release_dates"] as? [String: Any])?["results"] as? [[String: Any]] ?? []
                let us = dates.first { $0["iso_3166_1"] as? String == "US" }?["release_dates"] as? [[String: Any]] ?? []
                info.certification = us.compactMap { $0["certification"] as? String }.first { !$0.isEmpty } ?? ""
            }
        }

        let mdbKey = UserDefaults.standard.string(forKey: "mdblistKey") ?? ""
        if !mdbKey.isEmpty {
            let url = "https://api.mdblist.com/imdb/\(isSeries ? "show" : "movie")/\(id)?apikey=\(mdbKey)"
            let data = await MediaServerService.json(url) as? [String: Any]
            let ratings = data?["ratings"] as? [[String: Any]] ?? []
            func value(_ source: String) -> Double? {
                let v = (ratings.first { $0["source"] as? String == source }?["value"] as? NSNumber)?.doubleValue
                return (v ?? 0) > 0 ? v : nil
            }
            if let v = value("imdb") { info.imdb = String(format: "%.1f", v) }
            let rows: [(String, String, String)] = [
                ("tomatoes", "Rotten Tomatoes", "%.0f%%"), ("popcorn", "Audience", "%.0f%%"),
                ("metacritic", "Metacritic", "%.0f"), ("letterboxd", "Letterboxd", "%.1f"),
                ("trakt", "Trakt", "%.0f%%"), ("rogerebert", "Roger Ebert", "%.1f")
            ]
            info.scores = rows.compactMap { source, name, format in
                value(source).map { name + " " + String(format: format, $0) }
            }
        }

        let omdbKey = UserDefaults.standard.string(forKey: "omdbKey") ?? ""
        if !omdbKey.isEmpty {
            let data = await MediaServerService.json("https://www.omdbapi.com/?i=\(id)&apikey=\(omdbKey)") as? [String: Any]
            if let awards = data?["Awards"] as? String, awards != "N/A" { info.awards = awards }
        }
        return info
    }
}

struct DetailInfoView: View {
    let item: MediaItem
    @State private var info = MovieInfo()

    private var meta: [String] {
        [item.releaseInfo ?? "",
         info.runtime.isEmpty ? (item.runtime ?? "") : info.runtime,
         (item.genres ?? []).prefix(3).joined(separator: ", ")].filter { !$0.isEmpty }
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .font(.caption2.bold())
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 6))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !info.tagline.isEmpty {
                Text(info.tagline).font(.callout.weight(.semibold))
            }
            HStack(spacing: 14) {
                Text(meta.joined(separator: "  ·  ")).lineLimit(1)
                if !info.certification.isEmpty {
                    Text(info.certification)
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(.white.opacity(0.8), lineWidth: 2))
                }
            }
            .font(.caption.weight(.semibold))

            // Scores als gelijke labels op een eigen regel
            HStack(spacing: 10) {
                let imdb = info.imdb.isEmpty ? (item.imdbRating ?? "") : info.imdb
                if !imdb.isEmpty { badge("IMDb " + imdb) }
                if !info.tmdbScore.isEmpty { badge("TMDB " + info.tmdbScore) }
                ForEach(info.scores, id: \.self) { badge($0) }
            }

            if let description = info.overview.isEmpty ? item.description : info.overview, !description.isEmpty, description != "Plot unknown." {
                Text(description)
                    .font(.callout)
                    .lineLimit(3)
                    .frame(maxWidth: 1100, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            let credits = [info.director.isEmpty ? "" : tr(item.type == "series" ? "Created by" : "Directed by") + " " + info.director, info.awards]
                .filter { !$0.isEmpty }
            if !credits.isEmpty {
                Text(credits.joined(separator: "  ·  ")).font(.caption2).opacity(0.85).lineLimit(1)
            }
        }
        .foregroundStyle(.white)
        .task(id: item.id) {
            info = await MovieInfo.load(id: item.id, isSeries: item.type == "series")
        }
    }
}

/// Invulvelden voor de gratis sleutels van de scorediensten.
struct RatingKeysView: View {
    @AppStorage("mdblistKey") private var mdblistKey = ""
    @AppStorage("omdbKey") private var omdbKey = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("Ratings and awards")).font(.headline)
            SecureField("MDBList API key (mdblist.com)", text: $mdblistKey)
            SecureField("OMDb API key (omdbapi.com)", text: $omdbKey)
        }
        .foregroundStyle(.white)
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
    }
}

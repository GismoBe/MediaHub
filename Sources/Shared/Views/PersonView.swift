import SwiftUI

/// Acteurspagina: foto, biografie en de films en series waar die in speelt.
struct PersonView: View {
    let personId: Int
    let name: String
    @ObservedObject var cinemeta: CinemetaService

    private struct Credit: Identifiable {
        let id: Int
        let isSeries: Bool
        let title: String
        let poster: String
        let year: String
        let score: Double
        let votes: Int
    }

    @State private var photo: URL?
    @State private var details = ""
    @State private var bio = ""
    @State private var credits: [Credit] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                HStack(alignment: .top, spacing: 50) {
                    AsyncImage(url: photo) { $0.resizable().scaledToFill() } placeholder: { Color.white.opacity(0.1) }
                        .frame(width: 300, height: 420)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 16) {
                        Text(name.uppercased()).font(.system(size: 56, weight: .heavy))
                        Text(details).font(.caption.weight(.bold))
                        Text(bio).font(.caption).lineLimit(9).frame(maxWidth: 1100, alignment: .leading)
                    }
                }
                Text(tr("KNOWN FOR")).font(.title3.weight(.heavy))
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 36)], spacing: 40) {
                    ForEach(credits) { credit in
                        NavigationLink {
                            CreditDestination(tmdbId: credit.id, isSeries: credit.isSeries, title: credit.title,
                                              poster: credit.poster, cinemeta: cinemeta)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                AsyncImage(url: URL(string: credit.poster)) { $0.resizable().scaledToFill() }
                                    placeholder: { Color.white.opacity(0.1) }
                                    .frame(width: 250, height: 375)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                Text(credit.title).font(.caption.weight(.semibold)).lineLimit(1)
                                Text("★ \(String(format: "%.1f", credit.score))  ·  \(credit.year)").font(.caption2)
                            }
                            .frame(width: 250, alignment: .leading)
                        }
                        .buttonStyle(MHFlatButtonStyle())
                    }
                }
            }
            .foregroundStyle(.white)
            .padding(40)
        }
        .background(MHBackground())
        .task { await load() }
    }

    private func load() async {
        let url = "https://api.themoviedb.org/3/person/\(personId)?append_to_response=combined_credits&language=\(TMDBService.language)&api_key=\(TMDBService.apiKey)"
        guard let d = await MediaServerService.json(url) as? [String: Any] else { return }
        if let path = d["profile_path"] as? String { photo = URL(string: "https://image.tmdb.org/t/p/h632" + path) }
        details = [d["known_for_department"] as? String, d["birthday"] as? String, d["place_of_birth"] as? String]
            .compactMap { $0 }.joined(separator: "  ·  ")
        bio = d["biography"] as? String ?? ""
        let cast = (d["combined_credits"] as? [String: Any])?["cast"] as? [[String: Any]] ?? []
        var seen = Set<Int>()
        credits = cast.compactMap { c -> Credit? in
            guard let id = c["id"] as? Int, let path = c["poster_path"] as? String, seen.insert(id).inserted else { return nil }
            // Talkshows en nieuws overslaan
            let genres = c["genre_ids"] as? [Int] ?? []
            if genres.contains(10767) || genres.contains(10763) { return nil }
            let date = (c["release_date"] ?? c["first_air_date"]) as? String ?? ""
            return Credit(id: id, isSeries: c["media_type"] as? String == "tv",
                          title: (c["title"] ?? c["name"]) as? String ?? "",
                          poster: "https://image.tmdb.org/t/p/w500" + path,
                          year: String(date.prefix(4)),
                          score: c["vote_average"] as? Double ?? 0,
                          votes: c["vote_count"] as? Int ?? 0)
        }
        .sorted { $0.votes > $1.votes }
        .prefix(30).map { $0 }
    }
}

/// Zoekt eerst het IMDb-nummer op, zodat streams gevonden worden.
struct CreditDestination: View {
    let tmdbId: Int
    let isSeries: Bool
    let title: String
    let poster: String
    @ObservedObject var cinemeta: CinemetaService
    @State private var item: MediaItem?

    var body: some View {
        Group {
            if let item {
                MediaDetailView(item: item, cinemeta: cinemeta)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).background(MHBackground())
            }
        }
        .task {
            guard item == nil else { return }
            let url = "https://api.themoviedb.org/3/\(isSeries ? "tv" : "movie")/\(tmdbId)/external_ids?api_key=\(TMDBService.apiKey)"
            let d = await MediaServerService.json(url) as? [String: Any]
            item = MediaItem(id: d?["imdb_id"] as? String ?? "tmdb:\(tmdbId)", name: title,
                             type: isSeries ? "series" : "movie", poster: poster, background: nil,
                             description: nil, releaseInfo: nil, imdbRating: nil, genres: nil,
                             runtime: nil, cast: nil, videos: nil, trailers: nil)
        }
    }
}

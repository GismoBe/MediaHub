import Foundation

struct SubtitleTrack: Identifiable, Hashable {
    let id: String
    let lang: String
    let url: String
}

struct OpenSubtitlesResponse: Decodable {
    let subtitles: [RawSubtitle]

    struct RawSubtitle: Decodable {
        let id: String?
        let url: String?
        let lang: String?
    }
}

enum OpenSubtitlesService {
    /// Zet de leesbare taalnaam uit Settings om naar de 3-letterige OpenSubtitles-taalcode.
    static func languageCode(for setting: String) -> String? {
        switch setting {
        case "Nederlands": return "dut"
        case "English":    return "eng"
        case "Français":   return "fre"
        case "Deutsch":    return "ger"
        case "Español":    return "spa"
        default:           return nil
        }
    }

    static func fetchSubtitles(type: String, imdbId: String, preferredLanguage: String) async -> [SubtitleTrack] {
        guard let url = URL(string: "https://opensubtitles-v3.strem.io/subtitles/\(type)/\(imdbId).json") else {
            return []
        }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let decoded = try JSONDecoder().decode(OpenSubtitlesResponse.self, from: data)
            let tracks: [SubtitleTrack] = decoded.subtitles.compactMap { raw in
                guard let urlStr = raw.url, !urlStr.isEmpty else { return nil }
                return SubtitleTrack(
                    id: raw.id ?? urlStr,
                    lang: (raw.lang ?? "unknown").lowercased(),
                    url: urlStr
                )
            }

            if let targetCode = languageCode(for: preferredLanguage) {
                let matching = tracks.filter { $0.lang == targetCode || $0.lang.hasPrefix(targetCode.prefix(2)) }
                return matching.isEmpty ? Array(tracks.prefix(5)) : Array(matching.prefix(10))
            }

            return Array(tracks.prefix(10))
        } catch {
            print("OpenSubtitles error: \(error)")
            return []
        }
    }
}

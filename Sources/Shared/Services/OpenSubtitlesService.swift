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
        case "Nederlands", "Dutch": return "dut"
        case "English":    return "eng"
        case "Français", "French":   return "fre"
        case "Deutsch", "German":    return "ger"
        case "Español", "Spanish":    return "spa"
        case "Italian": return "ita"
        case "Portuguese": return "por"
        case "Portuguese (Brazil)": return "pob"
        case "Polish": return "pol"
        case "Swedish": return "swe"
        case "Turkish": return "tur"
        case "Russian": return "rus"
        case "Arabic": return "ara"
        case "Hindi": return "hin"
        case "Japanese": return "jpn"
        case "Korean": return "kor"
        case "Chinese (Simplified)": return "chi"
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
                // Dezelfde taal komt onder verschillende codes voor
                let aliases = ["dut": ["dut", "nld", "nl"], "fre": ["fre", "fra", "fr"],
                               "ger": ["ger", "deu", "de"], "chi": ["chi", "zho", "zh"]]
                let codes = aliases[targetCode] ?? [targetCode, String(targetCode.prefix(2))]
                let matching = tracks.filter { codes.contains($0.lang) }
                    .map { SubtitleTrack(id: $0.id, lang: targetCode, url: $0.url) }
                if !matching.isEmpty { return Array(matching.prefix(6)) }
            }

            // Anders: Nederlands, Engels en Frans eerst
            let order = ["dut": 0, "nld": 0, "eng": 1, "fre": 2]
            return Array(tracks.sorted { order[$0.lang, default: 9] < order[$1.lang, default: 9] }.prefix(10))
        } catch {
            print("OpenSubtitles error: \(error)")
            return []
        }
    }
}

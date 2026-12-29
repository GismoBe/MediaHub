import Foundation
import Security

/// Eigen account op opensubtitles.com (REST API). Wachtwoord en sleutel staan in de Keychain.
enum OpenSubtitlesAccount {
    static func read(_ key: String) -> String {
        var query = base(key)
        query[kSecReturnData as String] = true
        var out: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    static func save(_ value: String, _ key: String) {
        SecItemDelete(base(key) as CFDictionary)
        guard !value.isEmpty else { return }
        var item = base(key)
        item[kSecValueData as String] = Data(value.utf8)
        SecItemAdd(item as CFDictionary, nil)
    }

    private static func base(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "mediahub.opensubtitles",
         kSecAttrAccount as String: key]
    }

    /// Vul hier eenmalig de API-sleutel van je app in (opensubtitles.com → API consumers).
    static let appKey = ""

    static var apiKey: String { appKey.isEmpty ? read("apiKey") : appKey }

    static var isSignedIn: Bool { !read("token").isEmpty }

    private static func request(_ path: String, body: [String: Any]? = nil) async -> [String: Any]? {
        guard let url = URL(string: "https://api.opensubtitles.com/api/v1/" + path) else { return nil }
        var request = URLRequest(url: url)
        request.setValue(apiKey, forHTTPHeaderField: "Api-Key")
        request.setValue("MediaHub v1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let token = read("token")
        if !token.isEmpty { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        if let body {
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    static func signIn(apiKey: String, username: String, password: String) async -> Bool {
        save(apiKey.trimmingCharacters(in: .whitespaces), "apiKey")
        save("", "token")
        let result = await request("login", body: ["username": username, "password": password])
        guard let token = result?["token"] as? String else { return false }
        save(token, "token")
        return true
    }

    static func signOut() { save("", "token") }

    /// id is "tt123" voor films of "tt123:seizoen:aflevering" voor series.
    static func search(id: String, language: String) async -> [SubtitleTrack] {
        let codes = ["dut": "nl", "eng": "en", "fre": "fr", "ger": "de", "spa": "es", "ita": "it",
                     "por": "pt-pt", "pob": "pt-br", "pol": "pl", "swe": "sv", "tur": "tr",
                     "rus": "ru", "ara": "ar", "hin": "hi", "jpn": "ja", "kor": "ko", "chi": "zh-cn"]
        let code = OpenSubtitlesService.languageCode(for: language).flatMap { codes[$0] } ?? "nl"
        let parts = id.split(separator: ":").map(String.init)
        guard isSignedIn, let first = parts.first, let number = Int(first.dropFirst(2)) else { return [] }
        // De API wil de parameters in alfabetische volgorde
        let path = parts.count == 3
            ? "subtitles?episode_number=\(parts[2])&languages=\(code)&parent_imdb_id=\(number)&season_number=\(parts[1])"
            : "subtitles?imdb_id=\(number)&languages=\(code)"
        let data = await request(path)?["data"] as? [[String: Any]] ?? []
        return data.prefix(5).compactMap { entry in
            guard let info = entry["attributes"] as? [String: Any],
                  let file = (info["files"] as? [[String: Any]])?.first?["file_id"] as? Int else { return nil }
            return SubtitleTrack(id: "os\(file)",
                                 lang: OpenSubtitlesService.languageCode(for: language) ?? "dut",
                                 url: "os:\(file)")
        }
    }

    /// Een download telt mee voor je daglimiet, dus pas opvragen bij het kiezen.
    static func downloadLink(_ value: String) async -> URL? {
        guard let file = Int(value.dropFirst(3)) else { return nil }
        let link = await request("download", body: ["file_id": file])?["link"] as? String
        return link.flatMap(URL.init(string:))
    }
}

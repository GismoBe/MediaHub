import Foundation

/// Zoekt en speelt af van je eigen Plex-, Jellyfin/Emby- of WebDAV-server.
@MainActor
enum MediaServerService {
    static var clientId: String {
        if let id = UserDefaults.standard.string(forKey: "mhClientId") { return id }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: "mhClientId")
        return id
    }

    private static var jellyfinHeader: String {
        "MediaBrowser Client=\"MediaHub\", Device=\"Apple TV\", DeviceId=\"\(clientId)\", Version=\"1.0\""
    }

    static func json(_ url: String, headers: [String: String] = [:], body: [String: Any]? = nil, post: Bool = false) async -> Any? {
        guard let link = URL(string: url) else { return nil }
        var request = URLRequest(url: link, timeoutInterval: 15)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }
        if post || body != nil { request.httpMethod = "POST" }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let code = (response as? HTTPURLResponse)?.statusCode, (200..<300).contains(code) else { return nil }
        return try? JSONSerialization.jsonObject(with: data)
    }

    private static func clean(_ address: String) -> String {
        var a = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if a.isEmpty { return "" }
        if !a.contains("://") { a = "http://" + a }
        while a.hasSuffix("/") { a.removeLast() }
        return a
    }

    private static func encode(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? s
    }

    // MARK: Jellyfin / Emby

    static func jellyfinSignIn(address: String, username: String, password: String) async -> Bool {
        let server = clean(address)
        let result = await json(server + "/Users/AuthenticateByName",
                                headers: ["Authorization": jellyfinHeader, "X-Emby-Authorization": jellyfinHeader],
                                body: ["Username": username, "Pw": password]) as? [String: Any]
        guard let token = result?["AccessToken"] as? String,
              let user = (result?["User"] as? [String: Any])?["Id"] as? String else { return false }
        OpenSubtitlesAccount.save(token, "jellyfinToken")
        OpenSubtitlesAccount.save(user, "jellyfinUser")
        return true
    }

    private static func jellyfinStreams(server: String, title: String, season: Int?, episode: Int?) async -> [FetchedStream] {
        let token = OpenSubtitlesAccount.read("jellyfinToken")
        let user = OpenSubtitlesAccount.read("jellyfinUser")
        guard !token.isEmpty else { return [] }
        let headers = ["X-Emby-Token": token]
        let type = season == nil ? "Movie" : "Series"
        let found = await json("\(server)/Users/\(user)/Items?Recursive=true&IncludeItemTypes=\(type)&Fields=MediaSources&searchTerm=\(encode(title))",
                               headers: headers) as? [String: Any]
        var items = found?["Items"] as? [[String: Any]] ?? []
        items = items.filter { ($0["Name"] as? String)?.caseInsensitiveCompare(title) == .orderedSame }
        if let season, let episode, let series = items.first?["Id"] as? String {
            let list = await json("\(server)/Shows/\(series)/Episodes?season=\(season)&userId=\(user)&Fields=MediaSources",
                                  headers: headers) as? [String: Any]
            items = (list?["Items"] as? [[String: Any]] ?? []).filter { $0["IndexNumber"] as? Int == episode }
        }
        return items.prefix(3).compactMap { item in
            guard let id = item["Id"] as? String else { return nil }
            let source = (item["MediaSources"] as? [[String: Any]])?.first
            let name = (source?["Path"] as? String)?.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init) ?? title
            return stream(id: "jf_" + id, provider: "Jellyfin", name: name,
                          url: "\(server)/Videos/\(id)/stream?static=true&api_key=\(token)",
                          bytes: (source?["Size"] as? NSNumber)?.doubleValue)
        }
    }

    // MARK: Plex

    static func plexHeaders(_ token: String = "") -> [String: String] {
        var h = ["X-Plex-Client-Identifier": clientId, "X-Plex-Product": "MediaHub"]
        if !token.isEmpty { h["X-Plex-Token"] = token }
        return h
    }

    private static func plexList(_ url: String, _ token: String) async -> [[String: Any]] {
        let result = await json(url, headers: plexHeaders(token)) as? [String: Any]
        return (result?["MediaContainer"] as? [String: Any])?["Metadata"] as? [[String: Any]] ?? []
    }

    private static func plexStreams(server: String, title: String, season: Int?, episode: Int?) async -> [FetchedStream] {
        let token = OpenSubtitlesAccount.read("plexToken")
        guard !token.isEmpty else { return [] }
        let type = season == nil ? "movie" : "show"
        var items = await plexList("\(server)/search?query=\(encode(title))", token).filter {
            $0["type"] as? String == type && ($0["title"] as? String)?.caseInsensitiveCompare(title) == .orderedSame
        }
        if let season, let episode, let show = items.first?["ratingKey"] as? String {
            items = await plexList("\(server)/library/metadata/\(show)/allLeaves", token).filter {
                $0["parentIndex"] as? Int == season && $0["index"] as? Int == episode
            }
        }
        return items.prefix(3).compactMap { item in
            guard let part = ((item["Media"] as? [[String: Any]])?.first?["Part"] as? [[String: Any]])?.first,
                  let key = part["key"] as? String else { return nil }
            let name = (part["file"] as? String)?.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init) ?? title
            return stream(id: "plex_" + key, provider: "Plex", name: name,
                          url: "\(server)\(key)?X-Plex-Token=\(token)",
                          bytes: (part["size"] as? NSNumber)?.doubleValue)
        }
    }

    private static func stream(id: String, provider: String, name: String, url: String, bytes: Double?) -> FetchedStream {
        let upper = name.uppercased()
        let quality = upper.contains("2160") || upper.contains("4K") ? "4K" : (upper.contains("720") ? "720p" : "1080p")
        return FetchedStream(id: id, quality: quality, badge: provider.uppercased(), isBest: false,
                             filename: name, provider: provider, url: url, isDebrid: true, qualityRank: 5,
                             fileSize: bytes.map { String(format: "%.1f GB", $0 / 1_073_741_824) })
    }

    // MARK: Alles samen

    static func fetchOwnServerStreams(title: String, season: Int?, episode: Int?,
                                      store: StreamingSourcesStore) async -> [FetchedStream] {
        var results: [FetchedStream] = []
        let plex = clean(store.plexURL)
        if !plex.isEmpty { results += await plexStreams(server: plex, title: title, season: season, episode: episode) }
        let jellyfin = clean(store.jellyfinURL)
        if !jellyfin.isEmpty { results += await jellyfinStreams(server: jellyfin, title: title, season: season, episode: episode) }
        let webdav = clean(store.webdavURL)
        if !webdav.isEmpty && season == nil {
            let file = title.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? title
            results.append(stream(id: "webdav_" + title, provider: "WebDAV", name: title + ".mkv",
                                  url: "\(webdav)/\(file).mkv", bytes: nil))
        }
        return results
    }
}

import Foundation

@MainActor
enum MediaServerService {
    /// Controleert Plex, Jellyfin/Emby en WebDAV op basis van de opgeslagen server-URL's.
    static func fetchOwnServerStreams(
        title: String,
        store: StreamingSourcesStore
    ) async -> [FetchedStream] {
        var results: [FetchedStream] = []

        let plex = store.plexURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !plex.isEmpty {
            results.append(
                FetchedStream(
                    id: "plex_\(title)",
                    quality: "Server",
                    badge: "PLEX",
                    isBest: false,
                    filename: "\(title) (Plex Media Server)",
                    provider: "Plex",
                    url: plex,
                    isDebrid: true,
                    qualityRank: 5
                )
            )
        }

        let jellyfin = store.jellyfinURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !jellyfin.isEmpty {
            results.append(
                FetchedStream(
                    id: "jellyfin_\(title)",
                    quality: "Server",
                    badge: "JELLYFIN",
                    isBest: false,
                    filename: "\(title) (Jellyfin / Emby Server)",
                    provider: "Jellyfin / Emby",
                    url: jellyfin,
                    isDebrid: true,
                    qualityRank: 5
                )
            )
        }

        let webdav = store.webdavURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !webdav.isEmpty {
            let safeTitle = title.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? title
            let separator = webdav.hasSuffix("/") ? "" : "/"
            results.append(
                FetchedStream(
                    id: "webdav_\(title)",
                    quality: "Server",
                    badge: "WEBDAV",
                    isBest: false,
                    filename: "\(title) (WebDAV Folder)",
                    provider: "WebDAV",
                    url: "\(webdav)\(separator)\(safeTitle).mkv",
                    isDebrid: true,
                    qualityRank: 5
                )
            )
        }

        return results
    }
}

import Foundation

struct FetchedStream: Identifiable, Hashable {
    let id: String
    let quality: String
    let badge: String
    let isBest: Bool
    let filename: String
    let provider: String
    let url: String
    let isDebrid: Bool
    let qualityRank: Int
    var fileSize: String? = nil
}

struct StremioStreamResponse: Decodable {
    let streams: [RawStremioStream]?

    struct BehaviorHints: Decodable {
        let videoSize: Int64?
    }

    struct RawStremioStream: Decodable {
        let name: String?
        let title: String?
        let description: String?
        let url: String?
        let infoHash: String?
        let behaviorHints: BehaviorHints?
    }
}

enum FileSizeParser {
    /// Zet bytes om naar bijv. "14.2 GB" of "850 MB"
    static func format(bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useGB, .useMB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }

    /// Haalt een bestandsgrootte zoals "18.4 GB" of "920 MB" uit de tekst van de stream
    static func extract(from text: String) -> String? {
        let pattern = #"(?i)(\d+(?:[.,]\d+)?\s?(?:GB|MB|TB))"#
        guard let range = text.range(of: pattern, options: .regularExpression) else {
            return nil
        }
        return String(text[range])
            .replacingOccurrences(of: ",", with: ".")
            .uppercased()
    }
}

@MainActor
enum StreamFetcherService {
    static func fetchStreams(
        type: String,
        imdbId: String,
        title: String = "",
        season: Int? = nil,
        episode: Int? = nil,
        store: StreamingSourcesStore
    ) async -> [FetchedStream] {
        // 1. Eigen mediaservers (Plex / Jellyfin / WebDAV) komen altijd bovenaan
        let serverStreams = title.isEmpty ? [] : await MediaServerService.fetchOwnServerStreams(title: title, store: store)

        let activeAddons = (store.builtInAddons + store.customAddons)
            .filter { $0.isEnabled && $0.id != "opensubtitles" }

        let targetId: String
        if type == "series", let s = season, let e = episode {
            targetId = "\(imdbId):\(s):\(e)"
        } else {
            targetId = imdbId
        }

        let debridProvider = activeDebrid(from: store)
        var collected: [FetchedStream] = serverStreams

        await withTaskGroup(of: [FetchedStream].self) { group in
            for addon in activeAddons {
                guard let streamURL = buildStreamURL(
                    addon: addon,
                    type: type,
                    targetId: targetId,
                    debrid: debridProvider,
                    store: store
                ) else { continue }

                group.addTask {
                    await fetchFromAddon(
                        url: streamURL,
                        providerName: addon.name,
                        isDebridConfigured: debridProvider != nil
                    )
                }
            }

            for await result in group {
                collected.append(contentsOf: result)
            }
        }

        let preferred = UserDefaults.standard.string(forKey: "preferredQuality") ?? "Best available"
let targetRank: Int = {
    switch preferred {
    case "1080p": return 3
    case "720p":  return 2
    default:      return 4
    }
}()

let sorted = collected.sorted { a, b in
    let aMatches = (a.qualityRank == targetRank)
    let bMatches = (b.qualityRank == targetRank)
    if aMatches != bMatches { return aMatches }
    return a.qualityRank > b.qualityRank
}

        return sorted.enumerated().map { idx, item in
            let isBest = (idx == 0 && !sorted.isEmpty)
            return FetchedStream(
                id: item.id,
                quality: item.quality,
                badge: isBest ? "★ Best Quality" : item.badge,
                isBest: isBest,
                filename: item.filename,
                provider: item.provider,
                url: item.url,
                isDebrid: item.isDebrid,
                qualityRank: item.qualityRank,
                fileSize: item.fileSize
            )
        }
    }

    private struct DebridConfig {
        let key: String
        let paramName: String
        let cometService: String
    }

    private static func activeDebrid(from store: StreamingSourcesStore) -> DebridConfig? {
        let tb = store.torboxKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !tb.isEmpty { return DebridConfig(key: tb, paramName: "torbox", cometService: "torbox") }

        let rd = store.realDebridKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !rd.isEmpty { return DebridConfig(key: rd, paramName: "realdebrid", cometService: "realdebrid") }

        let ad = store.allDebridKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !ad.isEmpty { return DebridConfig(key: ad, paramName: "alldebrid", cometService: "alldebrid") }

        let pm = store.premiumizeKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !pm.isEmpty { return DebridConfig(key: pm, paramName: "premiumize", cometService: "premiumize") }

        return nil
    }

    private static func buildStreamURL(
        addon: StremioAddonItem,
        type: String,
        targetId: String,
        debrid: DebridConfig?,
        store: StreamingSourcesStore
    ) -> URL? {
        var base = addon.manifestURL
        if base.hasSuffix("/manifest.json") {
            base = String(base.dropLast("/manifest.json".count))
        }
        while base.hasSuffix("/") { base.removeLast() }

        if addon.isBuiltIn {
            switch addon.id {
            case "torrentio", "torrentsdb":
                if let d = debrid {
                    base = "\(base)/\(d.paramName)=\(d.key)"
                }

            case "comet":
                if let d = debrid {
                    let config: [String: Any] = [
                        "debridService": d.cometService,
                        "debridApiKey": d.key,
                        "cachedOnly": true,
                        "maxResultsPerResolution": 3
                    ]
                    if let data = try? JSONSerialization.data(withJSONObject: config) {
                        let b64 = data.base64EncodedString()
                        base = "\(base)/\(b64)"
                    }
                }

            case "mediafusion":
                if let d = debrid {
                    let config: [String: Any] = [
                        "streaming_provider": [
                            "service": d.cometService,
                            "token": d.key
                        ]
                    ]
                    if let data = try? JSONSerialization.data(withJSONObject: config) {
                        let b64 = data.base64EncodedString()
                        base = "\(base)/\(b64)"
                    }
                }

            case "easynews":
                let user = store.easynewsUser.trimmingCharacters(in: .whitespacesAndNewlines)
                let pass = store.easynewsPass.trimmingCharacters(in: .whitespacesAndNewlines)
                if !user.isEmpty && !pass.isEmpty {
                    let raw = "username=\(user)&password=\(pass)"
                    if let enc = raw.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) {
                        base = "\(base)/\(enc)"
                    }
                }

            default:
                break
            }
        }

        return URL(string: "\(base)/stream/\(type)/\(targetId).json")
    }

    private static func fetchFromAddon(
        url: URL,
        providerName: String,
        isDebridConfigured: Bool
    ) async -> [FetchedStream] {
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 12
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return []
            }
            let decoded = try JSONDecoder().decode(StremioStreamResponse.self, from: data)
            let rawStreams = decoded.streams ?? []

            return rawStreams.compactMap { raw -> FetchedStream? in
                guard let streamURL = raw.url, !streamURL.isEmpty else { return nil }
                let combinedText = [raw.name, raw.title, raw.description].compactMap { $0 }.joined(separator: " ")
                let (quality, rank) = detectQuality(in: combinedText)
                let cleanFilename = (raw.title ?? raw.description ?? raw.name ?? "Stream")
                    .components(separatedBy: .newlines)
                    .first?
                    .trimmingCharacters(in: .whitespacesAndNewlines) ?? "Stream"

                let parsedSize: String? = {
                    if let bytes = raw.behaviorHints?.videoSize, bytes > 0 {
                        return FileSizeParser.format(bytes: bytes)
                    }
                    return FileSizeParser.extract(from: combinedText)
                }()

                let isDebrid = isDebridConfigured
                    || combinedText.localizedCaseInsensitiveContains("RD+")
                    || combinedText.localizedCaseInsensitiveContains("TB+")
                    || combinedText.localizedCaseInsensitiveContains("AD+")
                    || combinedText.localizedCaseInsensitiveContains("PM+")
                    || combinedText.localizedCaseInsensitiveContains("debrid")

                return FetchedStream(
                    id: streamURL,
                    quality: quality,
                    badge: isDebrid ? "DEBRID" : "STREAM",
                    isBest: false,
                    filename: cleanFilename,
                    provider: providerName,
                    url: streamURL,
                    isDebrid: isDebrid,
                    qualityRank: rank,
                    fileSize: parsedSize
                )
            }
        } catch {
            print("StreamFetcher error (\(providerName)): \(error.localizedDescription)")
            return []
        }
    }

    private static func detectQuality(in text: String) -> (String, Int) {
        let lower = text.lowercased()
        if lower.contains("2160p") || lower.contains("4k") || lower.contains("uhd") {
            return ("4K", 4)
        } else if lower.contains("1080p") || lower.contains("fhd") {
            return ("1080p", 3)
        } else if lower.contains("720p") || lower.contains("hd") {
            return ("720p", 2)
        } else if lower.contains("480p") {
            return ("480p", 1)
        }
        return ("HD", 2)
    }
}

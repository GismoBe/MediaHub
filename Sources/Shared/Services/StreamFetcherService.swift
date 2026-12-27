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
}

struct StremioStreamResponse: Decodable {
    let streams: [RawStremioStream]?

    struct RawStremioStream: Decodable {
        let name: String?
        let title: String?
        let description: String?
        let url: String?
        let infoHash: String?
    }
}

@MainActor
enum StreamFetcherService {
    /// Haalt echte streams op uit alle ingeschakelde ingebouwde en eigen Stremio-addons.
    static func fetchStreams(
        type: String,
        imdbId: String,
        season: Int? = nil,
        episode: Int? = nil,
        store: StreamingSourcesStore
    ) async -> [FetchedStream] {
        let activeAddons = (store.builtInAddons + store.customAddons)
            .filter { $0.isEnabled && $0.id != "opensubtitles" }

        let targetId: String
        if type == "series", let s = season, let e = episode {
            targetId = "\(imdbId):\(s):\(e)"
        } else {
            targetId = imdbId
        }

        let debridProvider = activeDebrid(from: store)
        var collected: [FetchedStream] = []

        await withTaskGroup(of: [FetchedStream].self) { group in
            for addon in activeAddons {
                guard let streamURL = buildStreamURL(
                    addon: addon,
                    type: type,
                    targetId: targetId,
                    debrid: debridProvider
                ) else { continue }

                group.addTask {
                    await fetchFromAddon(url: streamURL, providerName: addon.name, isDebridConfigured: debridProvider != nil)
                }
            }

            for await result in group {
                collected.append(contentsOf: result)
            }
        }

        // Sorteer op hoogste kwaliteit (4K eerst, daarna 1080p, 720p, overig)
        let sorted = collected.sorted { $0.qualityRank > $1.qualityRank }

        // Markeer de allerbeste stream met "★ Best Quality"
        return sorted.enumerated().map { idx, item in
            let isBest = (idx == 0)
            return FetchedStream(
                id: item.id,
                quality: item.quality,
                badge: isBest ? "★ Best Quality" : (item.isDebrid ? "DEBRID" : "STREAM"),
                isBest: isBest,
                filename: item.filename,
                provider: item.provider,
                url: item.url,
                isDebrid: item.isDebrid,
                qualityRank: item.qualityRank
            )
        }
    }

    private struct DebridConfig {
        let key: String
        let paramName: String // "torbox", "realdebrid", "alldebrid", "premiumize"
    }

    private static func activeDebrid(from store: StreamingSourcesStore) -> DebridConfig? {
        let tb = store.torboxKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !tb.isEmpty { return DebridConfig(key: tb, paramName: "torbox") }

        let rd = store.realDebridKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !rd.isEmpty { return DebridConfig(key: rd, paramName: "realdebrid") }

        let ad = store.allDebridKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !ad.isEmpty { return DebridConfig(key: ad, paramName: "alldebrid") }

        let pm = store.premiumizeKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !pm.isEmpty { return DebridConfig(key: pm, paramName: "premiumize") }

        return nil
    }

    private static func buildStreamURL(
        addon: StremioAddonItem,
        type: String,
        targetId: String,
        debrid: DebridConfig?
    ) -> URL? {
        var base = addon.manifestURL
        if base.hasSuffix("/manifest.json") {
            base = String(base.dropLast("/manifest.json".count))
        }
        while base.hasSuffix("/") {
            base.removeLast()
        }

        // Voor ingebouwde debrid-addons voegen we de API-key toe aan het pad
        if addon.isBuiltIn, let d = debrid {
            switch addon.id {
            case "torrentio":
                base = "\(base)/\(d.paramName)=\(d.key)"
            case "torrentsdb":
                base = "\(base)/\(d.paramName)=\(d.key)"
            case "comet", "mediafusion":
                // Comet / MediaFusion gebruiken een base64-configuratie of eigen manifest-URL
                // Als de gebruiker een eigen geconfigureerde URL in "Your add-ons" zet, wordt die direct gebruikt.
                break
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
            request.timeoutInterval = 10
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
                    qualityRank: rank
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

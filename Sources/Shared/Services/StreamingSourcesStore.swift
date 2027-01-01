import SwiftUI

struct StremioAddonItem: Identifiable, Codable, Equatable {
    let id: String
    var name: String
    var description: String
    var manifestURL: String
    var isEnabled: Bool
    var isBuiltIn: Bool
}

@MainActor
class StreamingSourcesStore: ObservableObject {
    @Published var torboxKey: String = "" { didSet { UserDefaults.standard.set(torboxKey, forKey: "mh_torboxKey") } }
    @Published var realDebridKey: String = "" { didSet { UserDefaults.standard.set(realDebridKey, forKey: "mh_realDebridKey") } }
    @Published var allDebridKey: String = "" { didSet { UserDefaults.standard.set(allDebridKey, forKey: "mh_allDebridKey") } }
    @Published var premiumizeKey: String = "" { didSet { UserDefaults.standard.set(premiumizeKey, forKey: "mh_premiumizeKey") } }
    @Published var offcloudKey: String = "" { didSet { UserDefaults.standard.set(offcloudKey, forKey: "mh_offcloudKey") } }
    @Published var easynewsUser: String = "" { didSet { UserDefaults.standard.set(easynewsUser, forKey: "mh_easynewsUser") } }
    @Published var easynewsPass: String = "" { didSet { UserDefaults.standard.set(easynewsPass, forKey: "mh_easynewsPass") } }

    @Published var plexURL: String = "" { didSet { UserDefaults.standard.set(plexURL, forKey: "mh_plexURL") } }
    @Published var jellyfinURL: String = "" { didSet { UserDefaults.standard.set(jellyfinURL, forKey: "mh_jellyfinURL") } }
    @Published var webdavURL: String = "" { didSet { UserDefaults.standard.set(webdavURL, forKey: "mh_webdavURL") } }

    @Published var builtInAddons: [StremioAddonItem] = StremioAddonItem.defaults {
        didSet { saveBuiltInAddons() }
    }
    @Published var customAddons: [StremioAddonItem] = [] {
        didSet { saveCustomAddons() }
    }

    init() {
        loadAll()
    }

    var enabledBuiltInCount: Int {
        builtInAddons.filter { $0.isEnabled }.count
    }

    @Published var verifyStatus: [String: String] = [:]
    @Published var verifyingProvider: String?

    func verifyKey(provider: String, rawKey: String) async {
        let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            verifyStatus[provider] = "Missing API key"
            return
        }
        verifyingProvider = provider
        defer { verifyingProvider = nil }

        let endpoint: (url: String, bearer: Bool)? = {
            switch provider {
            case "Real-Debrid":
                let enc = key.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? key
                return ("https://api.real-debrid.com/rest/1.0/user?auth_token=\(enc)", true)
            case "TorBox":
                return ("https://api.torbox.app/v1/api/user/me", true)
            case "AllDebrid":
                let enc = key.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? key
                return ("https://api.alldebrid.com/v4/user?agent=MediaHub&apikey=\(enc)", false)
            case "Premiumize":
                let enc = key.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? key
                return ("https://www.premiumize.me/api/account/info?apikey=\(enc)", false)
            case "Offcloud":
                return ("https://offcloud.com/api/account/info", true)
            default:
                return nil
            }
        }()

        guard let ep = endpoint, let url = URL(string: ep.url) else {
            verifyStatus[provider] = "Invalid API key"
            return
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        if ep.bearer {
            request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                verifyStatus[provider] = "Invalid API key"
                return
            }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                if let status = json["status"] as? String, status.lowercased() == "error" {
                    verifyStatus[provider] = "Invalid API key"
                    return
                }
                if let success = json["success"] as? Bool, success == false {
                    verifyStatus[provider] = "Invalid API key"
                    return
                }
            }
            verifyStatus[provider] = "Verified"
        } catch {
            verifyStatus[provider] = "Invalid API key"
        }
    }

    func addCustomAddon(rawURL: String) {
        var cleaned = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        if !cleaned.lowercased().hasPrefix("http") {
            cleaned = "https://" + cleaned
        }
        if cleaned.hasSuffix("/manifest.json") {
            cleaned = String(cleaned.dropLast("/manifest.json".count))
        }
        while cleaned.hasSuffix("/") {
            cleaned.removeLast()
        }
        let manifest = cleaned + "/manifest.json"
        guard !customAddons.contains(where: { $0.manifestURL == manifest }) else { return }

        let host = URL(string: cleaned)?.host ?? "Custom Add-on"
        let item = StremioAddonItem(
            id: UUID().uuidString,
            name: host,
            description: cleaned,
            manifestURL: manifest,
            isEnabled: true,
            isBuiltIn: false
        )
        customAddons.append(item)
    }

    func removeCustomAddon(_ addon: StremioAddonItem) {
        customAddons.removeAll { $0.id == addon.id }
    }

    private func loadAll() {
        torboxKey = UserDefaults.standard.string(forKey: "mh_torboxKey") ?? ""
        realDebridKey = UserDefaults.standard.string(forKey: "mh_realDebridKey") ?? ""
        allDebridKey = UserDefaults.standard.string(forKey: "mh_allDebridKey") ?? ""
        premiumizeKey = UserDefaults.standard.string(forKey: "mh_premiumizeKey") ?? ""
        offcloudKey = UserDefaults.standard.string(forKey: "mh_offcloudKey") ?? ""
        easynewsUser = UserDefaults.standard.string(forKey: "mh_easynewsUser") ?? ""
        easynewsPass = UserDefaults.standard.string(forKey: "mh_easynewsPass") ?? ""

        plexURL = UserDefaults.standard.string(forKey: "mh_plexURL") ?? ""
        jellyfinURL = UserDefaults.standard.string(forKey: "mh_jellyfinURL") ?? ""
        webdavURL = UserDefaults.standard.string(forKey: "mh_webdavURL") ?? ""

        if let data = UserDefaults.standard.data(forKey: "mh_builtInAddons"),
           let decoded = try? JSONDecoder().decode([StremioAddonItem].self, from: data),
           !decoded.isEmpty {
            builtInAddons = decoded.filter { $0.id != "mediafusion" }
        }
        if let data = UserDefaults.standard.data(forKey: "mh_customAddons"),
           let decoded = try? JSONDecoder().decode([StremioAddonItem].self, from: data) {
            customAddons = decoded
        }
    }

    private func saveBuiltInAddons() {
        if let data = try? JSONEncoder().encode(builtInAddons) {
            UserDefaults.standard.set(data, forKey: "mh_builtInAddons")
        }
    }

    private func saveCustomAddons() {
        if let data = try? JSONEncoder().encode(customAddons) {
            UserDefaults.standard.set(data, forKey: "mh_customAddons")
        }
    }
}

extension StremioAddonItem {
    static let defaults: [StremioAddonItem] = [
        StremioAddonItem(
            id: "torrentio",
            name: "Torrentio",
            description: "Searches the major public torrent indexes. Your debrid key stays on this device.",
            manifestURL: "https://torrentio.strem.fun/manifest.json",
            isEnabled: true,
            isBuiltIn: true
        ),
        StremioAddonItem(
            id: "comet",
            name: "Comet",
            description: "Fast search that only lists sources already cached on your debrid account.",
            manifestURL: "https://comet.elfhosted.com/manifest.json",
            isEnabled: true,
            isBuiltIn: true
        ),
        StremioAddonItem(
            id: "easynews",
            name: "Easynews",
            description: "Usenet streams from your Easynews account, through the Easynews++ add-on.",
            manifestURL: "https://easynews.elfhosted.com/manifest.json",
            isEnabled: false,
            isBuiltIn: true
        ),
        StremioAddonItem(
            id: "torrentsdb",
            name: "TorrentsDB",
            description: "A second large torrent index. Works with Real-Debrid or TorBox.",
            manifestURL: "https://torrentsdb.com/manifest.json",
            isEnabled: false,
            isBuiltIn: true
        ),
        StremioAddonItem(
            id: "opensubtitles",
            name: "OpenSubtitles v3",
            description: "Automatic subtitles for movies and series in your preferred language.",
            manifestURL: "https://opensubtitles-v3.strem.io/manifest.json",
            isEnabled: true,
            isBuiltIn: true
        )
    ]
}

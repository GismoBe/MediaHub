import Foundation

enum SourceType: String, CaseIterable, Identifiable {
    // Debrid Accounts
    case realDebrid = "Real-Debrid"
    case torBox = "TorBox"
    case allDebrid = "AllDebrid"
    case premiumize = "Premiumize"
    case easynews = "Easynews"

    // Media Servers
    case plex = "Plex"
    case jellyfinEmby = "Jellyfin or Emby"
    case webdav = "WebDAV folder"

    var id: String { rawValue }

    var isDebrid: Bool {
        switch self {
        case .realDebrid, .torBox, .allDebrid, .premiumize, .easynews:
            return true
        case .plex, .jellyfinEmby, .webdav:
            return false
        }
    }

    var placeholder: String {
        switch self {
        case .plex, .jellyfinEmby, .webdav:
            return "https://jouw-server.adres"
        default:
            return "Plak je API-key of token"
        }
    }
}

class StreamingSourcesStore: ObservableObject {
    @Published var credentials: [String: String] = [:]

    private let storageKey = "mediahub_streaming_sources"

    init() {
        if let saved = UserDefaults.standard.dictionary(forKey: storageKey) as? [String: String] {
            credentials = saved
        }
    }

    func value(for source: SourceType) -> String {
        credentials[source.rawValue] ?? ""
    }

    func isConfigured(_ source: SourceType) -> Bool {
        !value(for: source).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func save(_ value: String, for source: SourceType) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            credentials.removeValue(forKey: source.rawValue)
        } else {
            credentials[source.rawValue] = trimmed
        }
        UserDefaults.standard.set(credentials, forKey: storageKey)
    }
}

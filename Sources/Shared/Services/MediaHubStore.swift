import SwiftUI

struct UserProfile: Identifiable, Codable, Equatable {
    let id: String
    var name: String
    var avatarColorHex: String
    var isKids: Bool
}

struct HomeRowConfig: Identifiable, Codable, Equatable {
    let id: String
    var title: String
    var isEnabled: Bool
}

@MainActor
class MediaHubStore: ObservableObject {
    @Published var myList: [MediaItem] = [] {
        didSet { saveMyList() }
    }
    @Published var continueWatching: [MediaItem] = [] {
        didSet { saveContinueWatching() }
    }
    @Published var profiles: [UserProfile] = [
        UserProfile(id: "default", name: "Gismo", avatarColorHex: "#2DD4BF", isKids: false),
        UserProfile(id: "kids", name: "Kids", avatarColorHex: "#F59E0B", isKids: true)
    ] {
        didSet { saveProfiles() }
    }
    @Published var activeProfileId: String = "default" {
        didSet { UserDefaults.standard.set(activeProfileId, forKey: "activeProfileId") }
    }
    @Published var homeRows: [HomeRowConfig] = HomeRowConfig.defaultRows {
        didSet { saveHomeRows() }
    }

    var activeProfile: UserProfile {
        profiles.first(where: { $0.id == activeProfileId }) ?? profiles[0]
    }

    init() {
        loadAll()
    }

    func toggleMyList(_ item: MediaItem) {
        if let index = myList.firstIndex(where: { $0.id == item.id }) {
            myList.remove(at: index)
        } else {
            myList.insert(item, at: 0)
        }
    }

    func isInMyList(_ item: MediaItem) -> Bool {
        myList.contains(where: { $0.id == item.id })
    }

    func markAsWatched(_ item: MediaItem) {
        continueWatching.removeAll { $0.id == item.id }
        continueWatching.insert(item, at: 0)
        if continueWatching.count > 15 {
            continueWatching = Array(continueWatching.prefix(15))
        }
    }

    func addProfile(name: String, colorHex: String, isKids: Bool) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let newProfile = UserProfile(
            id: UUID().uuidString,
            name: trimmed,
            avatarColorHex: colorHex,
            isKids: isKids
        )
        profiles.append(newProfile)
        activeProfileId = newProfile.id
    }

    func deleteProfile(_ profile: UserProfile) {
        guard profiles.count > 1 else { return }
        profiles.removeAll { $0.id == profile.id }
        if activeProfileId == profile.id, let first = profiles.first {
            activeProfileId = first.id
        }
    }

    func resetHomeRows() {
        homeRows = HomeRowConfig.defaultRows
    }

    private func loadAll() {
        if let data = UserDefaults.standard.data(forKey: "mh_myList"),
           let decoded = try? JSONDecoder().decode([MediaItem].self, from: data) {
            myList = decoded
        }
        if let data = UserDefaults.standard.data(forKey: "mh_continueWatching"),
           let decoded = try? JSONDecoder().decode([MediaItem].self, from: data) {
            continueWatching = decoded
        }
        if let data = UserDefaults.standard.data(forKey: "mh_profiles"),
           let decoded = try? JSONDecoder().decode([UserProfile].self, from: data),
           !decoded.isEmpty {
            profiles = decoded
        }
        if let savedId = UserDefaults.standard.string(forKey: "activeProfileId") {
            activeProfileId = savedId
        }
        if let data = UserDefaults.standard.data(forKey: "mh_homeRows"),
           let decoded = try? JSONDecoder().decode([HomeRowConfig].self, from: data),
           !decoded.isEmpty {
            homeRows = decoded
        }
    }

    private func saveMyList() {
        if let data = try? JSONEncoder().encode(myList) {
            UserDefaults.standard.set(data, forKey: "mh_myList")
        }
    }

    private func saveContinueWatching() {
        if let data = try? JSONEncoder().encode(continueWatching) {
            UserDefaults.standard.set(data, forKey: "mh_continueWatching")
        }
    }

    private func saveProfiles() {
        if let data = try? JSONEncoder().encode(profiles) {
            UserDefaults.standard.set(data, forKey: "mh_profiles")
        }
    }

    private func saveHomeRows() {
        if let data = try? JSONEncoder().encode(homeRows) {
            UserDefaults.standard.set(data, forKey: "mh_homeRows")
        }
    }
}

extension HomeRowConfig {
    static let defaultRows: [HomeRowConfig] = [
        HomeRowConfig(id: "trendingMovies", title: "Trending Movies", isEnabled: true),
        HomeRowConfig(id: "popularMovies", title: "Popular Movies", isEnabled: true),
        HomeRowConfig(id: "trendingSeries", title: "Trending Series", isEnabled: true),
        HomeRowConfig(id: "topRated", title: "Top Rated", isEnabled: true)
    ]
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = (int >> 16, int >> 8 & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (45, 212, 191)
        }
        self.init(
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255
        )
    }
}

import SwiftUI

struct UserProfile: Identifiable, Codable, Equatable {
    let id: String
    var name: String
    var avatarColorHex: String
    var isKids: Bool
    var pin: String? = nil
}

struct HomeRowConfig: Identifiable, Codable, Equatable {
    let id: String
    var title: String
    var isEnabled: Bool
}

@MainActor
class MediaHubStore: ObservableObject {
    @Published var myList: [MediaItem] = [] {
        didSet { if !isLoading { saveMyList() } }
    }
    @Published var continueWatching: [MediaItem] = [] {
        didSet { if !isLoading { saveContinueWatching() } }
    }
    /// Bewaart bekeken afleveringen als sleutels: "imdbId:season:episode"
    @Published var watchedEpisodes: Set<String> = [] {
        didSet { if !isLoading { saveWatchedEpisodes() } }
    }
    @Published var profiles: [UserProfile] = [] {
        didSet { saveProfiles() }
    }
    @Published var activeProfileId: String = "default" {
        didSet {
            UserDefaults.standard.set(activeProfileId, forKey: "activeProfileId")
            if !isLoading { loadProfileData() }
        }
    }
    @Published var homeRows: [HomeRowConfig] = HomeRowConfig.defaultRows {
        didSet { saveHomeRows() }
    }

    /// Voorkomt dat laden meteen weer opslaat.
    private var isLoading = false
    private static let profileKeys = ["mh_myList", "mh_continueWatching", "mh_watchedEpisodes"]

    /// Elk profiel krijgt eigen sleutels; zonder profielen blijven de oude gelden.
    private var suffix: String {
        profiles.contains { $0.id == activeProfileId } ? "_" + activeProfileId : ""
    }

    var activeProfile: UserProfile {
        profiles.first(where: { $0.id == activeProfileId }) ?? profiles.first
            ?? UserProfile(id: "default", name: "MediaHub", avatarColorHex: "#2DD4BF", isKids: false)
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

    // MARK: - Afleveringen bijhouden
    private func episodeKey(seriesId: String, season: Int, episode: Int) -> String {
        "\(seriesId):\(season):\(episode)"
    }

    func isEpisodeWatched(seriesId: String, season: Int, episode: Int) -> Bool {
        watchedEpisodes.contains(episodeKey(seriesId: seriesId, season: season, episode: episode))
    }

    func markEpisodeWatched(seriesId: String, season: Int, episode: Int) {
        watchedEpisodes.insert(episodeKey(seriesId: seriesId, season: season, episode: episode))
    }

    func toggleEpisodeWatched(seriesId: String, season: Int, episode: Int) {
        let key = episodeKey(seriesId: seriesId, season: season, episode: episode)
        if watchedEpisodes.contains(key) {
            watchedEpisodes.remove(key)
        } else {
            watchedEpisodes.insert(key)
        }
    }

    func watchedCount(for seriesId: String, in episodes: [CinemetaEpisode]) -> Int {
        episodes.filter { ep in
            guard let s = ep.season, let e = ep.episode else { return false }
            return isEpisodeWatched(seriesId: seriesId, season: s, episode: e)
        }.count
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
        profiles.removeAll { $0.id == profile.id }
        for key in Self.profileKeys + ["mh_progress", "mh_lastEpisode"] {
            UserDefaults.standard.removeObject(forKey: key + "_" + profile.id)
        }
        if activeProfileId == profile.id, let first = profiles.first {
            activeProfileId = first.id
        } else if profiles.isEmpty {
            loadProfileData()
        }
    }

    func setPIN(_ pin: String?, for id: String) {
        guard let index = profiles.firstIndex(where: { $0.id == id }) else { return }
        profiles[index].pin = pin
    }

    /// Zet de vroegere gedeelde pincode eenmalig over naar elk niet-kinderprofiel.
    private func adoptOldPIN() {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "profilePinEnabled"), let old = defaults.string(forKey: "profilePinCode"), !old.isEmpty {
            guard !profiles.isEmpty else { return }
            for index in profiles.indices where !profiles[index].isKids { profiles[index].pin = old }
        }
        defaults.removeObject(forKey: "profilePinEnabled")
        defaults.removeObject(forKey: "profilePinCode")
    }

    func resetHomeRows() {
        homeRows = HomeRowConfig.defaultRows
    }

    private func loadAll() {
        isLoading = true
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
        isLoading = false
        adoptOldPIN()
        loadProfileData()
    }

    private func loadProfileData() {
        adoptOldData()
        isLoading = true
        defer { isLoading = false }
        myList = loadItems("mh_myList")
        continueWatching = loadItems("mh_continueWatching")
        watchedEpisodes = Set(UserDefaults.standard.stringArray(forKey: "mh_watchedEpisodes" + suffix) ?? [])
    }

    private func loadItems(_ key: String) -> [MediaItem] {
        guard let data = UserDefaults.standard.data(forKey: key + suffix) else { return [] }
        return (try? JSONDecoder().decode([MediaItem].self, from: data)) ?? []
    }

    /// Geeft de bestaande, gedeelde gegevens eenmalig aan het eerste niet-kinderprofiel dat actief is.
    private func adoptOldData() {
        guard !suffix.isEmpty, !activeProfile.isKids else { return }
        let defaults = UserDefaults.standard
        for key in Self.profileKeys {
            if let old = defaults.object(forKey: key), defaults.object(forKey: key + suffix) == nil {
                defaults.set(old, forKey: key + suffix)
                defaults.removeObject(forKey: key)
            }
        }
    }

    private func saveMyList() {
        if let data = try? JSONEncoder().encode(myList) {
            UserDefaults.standard.set(data, forKey: "mh_myList" + suffix)
        }
    }

    private func saveContinueWatching() {
        if let data = try? JSONEncoder().encode(continueWatching) {
            UserDefaults.standard.set(data, forKey: "mh_continueWatching" + suffix)
        }
    }

    private func saveWatchedEpisodes() {
        UserDefaults.standard.set(Array(watchedEpisodes), forKey: "mh_watchedEpisodes" + suffix)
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

/// Onthoudt per profiel tot waar je keek in de interne speler.
enum PlaybackProgress {
    private static func store(_ name: String) -> String {
        name + "_" + (UserDefaults.standard.string(forKey: "activeProfileId") ?? "default")
    }

    static func position(for key: String) -> Double? {
        UserDefaults.standard.dictionary(forKey: store("mh_progress"))?[key] as? Double
    }

    static func save(_ seconds: Double, duration: Double, for key: String) {
        // De eerste 30 seconden tellen niet; na 95% is de titel uitgekeken.
        guard !key.isEmpty, seconds.isFinite, seconds > 30 else { return }
        if duration > 0 && seconds > duration * 0.9 {
            Task { @MainActor in TrackerSync.markWatched(key) }
        }
        var all = UserDefaults.standard.dictionary(forKey: store("mh_progress")) ?? [:]
        if duration > 0 && seconds > duration * 0.95 {
            all.removeValue(forKey: key)
        } else {
            all[key] = seconds
        }
        UserDefaults.standard.set(all, forKey: store("mh_progress"))
    }

    static func lastEpisode(of seriesId: String) -> (season: Int, episode: Int)? {
        let all = UserDefaults.standard.dictionary(forKey: store("mh_lastEpisode"))
        guard let pair = all?[seriesId] as? [Int], pair.count == 2 else { return nil }
        return (pair[0], pair[1])
    }

    static func setLastEpisode(of seriesId: String, season: Int, episode: Int) {
        var all = UserDefaults.standard.dictionary(forKey: store("mh_lastEpisode")) ?? [:]
        all[seriesId] = [season, episode]
        UserDefaults.standard.set(all, forKey: store("mh_lastEpisode"))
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

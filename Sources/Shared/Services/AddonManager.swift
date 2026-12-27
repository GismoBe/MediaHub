import Foundation
import SwiftUI

@MainActor
final class AddonManager: ObservableObject {
    static let shared = AddonManager()
    
    @Published var addons: [InstalledAddon] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let storageKey = "installed_stremio_addons"
    
    init() {
        loadAddons()
    }
    
    func loadAddons() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([InstalledAddon].self, from: data) else {
            return
        }
        self.addons = saved
    }
    
    private func saveAddons() {
        if let data = try? JSONEncoder().encode(addons) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
    
    func addAddon(urlString: String) async {
        let base = AddonClient.normalizeBaseURL(urlString)
        guard !base.isEmpty else { return }
        if addons.contains(where: { $0.baseURL == base }) {
            errorMessage = "Deze add-on is al toegevoegd."
            return
        }
        
        isLoading = true
        errorMessage = nil
        do {
            let manifest = try await AddonClient.shared.fetchManifest(from: base)
            let newAddon = InstalledAddon(baseURL: base, manifest: manifest)
            addons.append(newAddon)
            saveAddons()
        } catch {
            errorMessage = "Kon add-on niet laden: \(error.localizedDescription)"
        }
        isLoading = false
    }
    
    func removeAddon(_ addon: InstalledAddon) {
        addons.removeAll { $0.id == addon.id }
        saveAddons()
    }
}

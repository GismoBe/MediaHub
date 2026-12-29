import SwiftUI

struct AddonsView: View {
    @ObservedObject var addonManager = AddonManager.shared
    @State private var newURL = ""
    
    var body: some View {
        NavigationStack {
            List {
                Section("Add-on toevoegen") {
                    TextField(tr("https://... of stremio://..."), text: $newURL)
                        .autocorrectionDisabled()
                    Button {
                        Task {
                            await addonManager.addAddon(urlString: newURL)
                            if addonManager.errorMessage == nil {
                                newURL = ""
                            }
                        }
                    } label: {
                        if addonManager.isLoading {
                            ProgressView()
                        } else {
                            Text(tr("Installeren"))
                        }
                    }
                    .disabled(newURL.trimmingCharacters(in: .whitespaces).isEmpty || addonManager.isLoading)
                    
                    if let error = addonManager.errorMessage {
                        Text(error)
                            .foregroundStyle(.red)
                            .font(.caption)
                    }
                }
                
                Section("Geïnstalleerde Add-ons (\(addonManager.addons.count))") {
                    ForEach(addonManager.addons) { addon in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(addon.manifest.name)
                                    .font(.headline)
                                Text(addon.baseURL)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                addonManager.removeAddon(addon)
                            } label: {
                                Image(systemName: "trash")
                            }
                        }
                    }
                }
            }
            .navigationTitle(tr("Add-ons"))
        }
    }
}

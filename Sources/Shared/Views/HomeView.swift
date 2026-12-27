import SwiftUI

struct HomeView: View {
    @ObservedObject var addonManager = AddonManager.shared
    @State private var catalogItems: [MetaPreview] = []
    @State private var isLoading = false
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if addonManager.addons.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "puzzlepiece.extension")
                                .font(.system(size: 48))
                                .foregroundStyle(.secondary)
                            Text("Nog geen add-ons geïnstalleerd")
                                .font(.headline)
                            Text("Ga naar het tabblad Add-ons om een Stremio manifest URL toe te voegen.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 80)
                    } else if isLoading {
                        ProgressView("Catalogus laden...")
                            .frame(maxWidth: .infinity)
                            .padding(.top, 80)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 16)], spacing: 20) {
                            ForEach(catalogItems) { item in
                                NavigationLink(destination: DetailView(preview: item)) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        AsyncImage(url: URL(string: item.poster ?? "")) { image in
                                            image
                                                .resizable()
                                                .aspectRatio(2/3, contentMode: .fill)
                                        } placeholder: {
                                            Rectangle()
                                                .fill(Color.gray.opacity(0.25))
                                                .aspectRatio(2/3, contentMode: .fill)
                                        }
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                        
                                        Text(item.name)
                                            .font(.caption)
                                            .lineLimit(1)
                                            .foregroundStyle(.primary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("StreamApp")
            .task(id: addonManager.addons) {
                await loadFirstCatalog()
            }
        }
    }
    
    private func loadFirstCatalog() async {
        guard let addon = addonManager.addons.first,
              let catalog = addon.manifest.catalogs?.first else {
            catalogItems = []
            return
        }
        isLoading = true
        do {
            catalogItems = try await AddonClient.shared.fetchCatalog(
                baseURL: addon.baseURL,
                type: catalog.type,
                id: catalog.id
            )
        } catch {
            catalogItems = []
        }
        isLoading = false
    }
}

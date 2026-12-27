import SwiftUI

struct DetailView: View {
    let preview: MetaPreview
    @ObservedObject var addonManager = AddonManager.shared
    
    @State private var detail: MetaDetail?
    @State private var streams: [StreamItem] = []
    @State private var isLoadingStreams = false
    @State private var selectedStreamURL: URL?
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let bg = detail?.background ?? preview.background ?? preview.poster,
                   let url = URL(string: bg) {
                    AsyncImage(url: url) { image in
                        image
                            .resizable()
                            .aspectRatio(16/9, contentMode: .fill)
                    } placeholder: {
                        Color.gray.opacity(0.2).aspectRatio(16/9, contentMode: .fill)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                
                Text(detail?.name ?? preview.name)
                    .font(.largeTitle.bold())
                
                if let desc = detail?.description ?? preview.description {
                    Text(desc)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                
                Divider()
                
                Text("Beschikbare Streams")
                    .font(.title3.bold())
                
                if isLoadingStreams {
                    ProgressView("Streams ophalen...")
                } else if streams.isEmpty {
                    Text("Geen directe streams gevonden.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(streams) { stream in
                        Button {
                            if let urlStr = stream.url, let url = URL(string: urlStr) {
                                selectedStreamURL = url
                            }
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(stream.name ?? "Stream")
                                        .font(.headline)
                                    Text(stream.displayTitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                                Spacer()
                                Image(systemName: "play.circle.fill")
                                    .font(.title2)
                            }
                            .padding()
                            .background(Color.secondary.opacity(0.15))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
        .navigationTitle(preview.name)
        .task {
            await loadData()
        }
        .fullScreenCover(item: $selectedStreamURL) { url in
            VideoPlayerView(url: url)
        }
    }
    
    private func loadData() async {
        isLoadingStreams = true
        for addon in addonManager.addons {
            if detail == nil, addon.manifest.types.contains(preview.type) {
                detail = try? await AddonClient.shared.fetchMeta(
                    baseURL: addon.baseURL,
                    type: preview.type,
                    id: preview.id
                )
            }
            if let found = try? await AddonClient.shared.fetchStreams(
                baseURL: addon.baseURL,
                type: preview.type,
                id: preview.id
            ) {
                streams.append(contentsOf: found)
            }
        }
        isLoadingStreams = false
    }
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}

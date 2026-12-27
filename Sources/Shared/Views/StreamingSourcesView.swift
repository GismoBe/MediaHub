import SwiftUI

struct StreamingSourcesView: View {
    @EnvironmentObject var store: StreamingSourcesStore
    @State private var activeSource: SourceType?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Add-ons find sources for a title; a debrid account turns them into something that can be played.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                // ACCOUNTS
                VStack(alignment: .leading, spacing: 10) {
                    Text("ACCOUNTS")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Text("One debrid account is enough. With more than one, Real-Debrid is tried first, then TorBox, AllDebrid and Premiumize.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    VStack(spacing: 10) {
                        ForEach(SourceType.allCases.filter { $0.isDebrid }) { source in
                            SourceRow(source: source, isConfigured: store.isConfigured(source)) {
                                activeSource = source
                            }
                        }
                    }
                }

                // MEDIA SERVERS
                VStack(alignment: .leading, spacing: 10) {
                    Text("YOUR MEDIA SERVERS")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Text("Plex, Jellyfin, Emby or a WebDAV folder. Your own copies are listed first and play straight from your server.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    VStack(spacing: 10) {
                        ForEach(SourceType.allCases.filter { !$0.isDebrid }) { source in
                            SourceRow(source: source, isConfigured: store.isConfigured(source)) {
                                activeSource = source
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Streaming sources")
        .sheet(item: $activeSource) { source in
            SourceConfigSheet(source: source)
                .environmentObject(store)
        }
    }
}

struct SourceRow: View {
    let source: SourceType
    let isConfigured: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(source.rawValue)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text(isConfigured ? "Active" : "Not set up")
                    .font(.subheadline)
                    .foregroundStyle(isConfigured ? .green : .secondary)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding()
            .background(Color.white.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        #if os(tvOS)
        .buttonStyle(.card)
        #else
        .buttonStyle(.plain)
        #endif
    }
}

struct SourceConfigSheet: View {
    let source: SourceType
    @EnvironmentObject var store: StreamingSourcesStore
    @Environment(\.dismiss) var dismiss
    @State private var input = ""

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text(source.rawValue)) {
                    TextField(source.placeholder, text: $input)
                        .autocorrectionDisabled()
                        #if !os(tvOS)
                        .textInputAutocapitalization(.never)
                        #endif
                }
                Section {
                    Button("Opslaan") {
                        store.save(input, for: source)
                        dismiss()
                    }
                    if store.isConfigured(source) {
                        Button("Verwijderen", role: .destructive) {
                            store.save("", for: source)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(source.rawValue)
            .onAppear {
                input = store.value(for: source)
            }
        }
    }
}

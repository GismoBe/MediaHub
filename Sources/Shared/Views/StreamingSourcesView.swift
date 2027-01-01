import SwiftUI

struct StreamingSourcesView: View {
    @EnvironmentObject var sourcesStore: StreamingSourcesStore
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue

    @State private var showBuiltInAddons = true
    @State private var showCustomAddons = true
    @State private var newAddonURL = ""
    @State private var activeEditor: SourceEditor?

    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    enum SourceEditor: String, Identifiable {
        case torbox, realDebrid, allDebrid, premiumize, offcloud, easynews
        case plex, jellyfin, webdav
        var id: String { rawValue }

        var title: String {
            switch self {
            case .torbox: return "TorBox"
            case .realDebrid: return "Real-Debrid"
            case .allDebrid: return "AllDebrid"
            case .premiumize: return "Premiumize"
            case .offcloud: return "Offcloud"
            case .easynews: return "Easynews"
            case .plex: return "Plex"
            case .jellyfin: return "Jellyfin or Emby"
            case .webdav: return "WebDAV folder"
            }
        }
    }

    @State private var openEditor: SourceEditor?
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                #if os(tvOS)
                Text(tr("Streaming sources"))
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)
                #endif
                MHSectionHeader(title: "Debrid & Usenet")

                sourceRow(title: "TorBox", configured: !sourcesStore.torboxKey.isEmpty, editor: .torbox)
                sourceRow(title: "Real-Debrid", configured: !sourcesStore.realDebridKey.isEmpty, editor: .realDebrid)
                sourceRow(title: "AllDebrid", configured: !sourcesStore.allDebridKey.isEmpty, editor: .allDebrid)
                sourceRow(title: "Premiumize", configured: !sourcesStore.premiumizeKey.isEmpty, editor: .premiumize)
                sourceRow(title: "Offcloud", configured: !sourcesStore.offcloudKey.isEmpty, editor: .offcloud)
                sourceRow(title: "Easynews", configured: !sourcesStore.easynewsUser.isEmpty, editor: .easynews)

                MHSectionHeader(title: "Your media servers")

                Text(tr("Plex, Jellyfin, Emby or a WebDAV folder. Your own copies are listed first and play straight from your server. Shared by every profile."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)

                sourceRow(title: "Plex", configured: !sourcesStore.plexURL.isEmpty, editor: .plex)
                sourceRow(title: "Jellyfin or Emby", configured: !sourcesStore.jellyfinURL.isEmpty, editor: .jellyfin)
                sourceRow(title: "WebDAV folder", configured: !sourcesStore.webdavURL.isEmpty, editor: .webdav)

                MHSectionHeader(title: "Add-ons")

                // Built-in add-ons
                VStack(spacing: 0) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { showBuiltInAddons.toggle() }
                    } label: {
                        HStack {
                            Text(tr("Built-in add-ons"))
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.white)
                            Spacer()
                            Text("\(sourcesStore.enabledBuiltInCount) of \(sourcesStore.builtInAddons.count) on")
                                .font(.subheadline)
                                .foregroundStyle(theme.accent)
                            Image(systemName: showBuiltInAddons ? "chevron.down" : "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(16)
                    }
                    .buttonStyle(MHFlatButtonStyle())

                    if showBuiltInAddons {
                        ForEach($sourcesStore.builtInAddons) { $addon in
                            Divider().overlay(Color.white.opacity(0.08))
                            HStack(alignment: .center, spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(addon.name)
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(.white)
                                    Text(addon.description)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Toggle("", isOn: $addon.isEnabled)
                                    .labelsHidden()
                                    .tint(theme.accent)
                            }
                            .padding(16)
                        }
                    }
                }
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // Your add-ons
                VStack(spacing: 0) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { showCustomAddons.toggle() }
                    } label: {
                        HStack {
                            Text(tr("Your add-ons"))
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.white)
                            Spacer()
                            Text(sourcesStore.customAddons.isEmpty ? "None yet" : "\(sourcesStore.customAddons.count) added")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Image(systemName: showCustomAddons ? "chevron.down" : "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(16)
                    }
                    .buttonStyle(MHFlatButtonStyle())

                    if showCustomAddons && !sourcesStore.customAddons.isEmpty {
                        ForEach($sourcesStore.customAddons) { $addon in
                            Divider().overlay(Color.white.opacity(0.08))
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(addon.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.white)
                                    Text(addon.description)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Toggle("", isOn: $addon.isEnabled)
                                    .labelsHidden()
                                    .tint(theme.accent)
                                Button(role: .destructive) {
                                    sourcesStore.removeCustomAddon(addon)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                        .foregroundStyle(.red.opacity(0.85))
                                }
                                .buttonStyle(MHFlatButtonStyle())
                            }
                            .padding(14)
                        }
                    }
                }
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // Add add-on
                VStack(spacing: 10) {
                    TextField(tr("https://... (the part before /manifest.json)"), text: $newAddonURL)
                        #if !os(tvOS)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                        #endif
                        .autocorrectionDisabled()
                        .padding(14)
                        .background(theme.cardBackground)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Color.white.opacity(0.1), lineWidth: 1)
                        )

                    Button {
                        sourcesStore.addCustomAddon(rawURL: newAddonURL)
                        newAddonURL = ""
                    } label: {
                        Text(tr("Add add-on"))
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(theme.cardBackground)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1))
                    }
                    .buttonStyle(MHFlatButtonStyle())
                }
                .padding(.top, 4)
            }
            .padding(40)
            .frame(maxWidth: 1500)
            .frame(maxWidth: .infinity)
        }
        .background(MHBackground())
        #if !os(tvOS)
        .navigationTitle(tr("Streaming sources"))
        #endif
        .sheet(item: $activeEditor) { editor in
            SourceEditorSheet(editor: editor, theme: theme)
                .environmentObject(sourcesStore)
        }
    }

    private func sourceRow(title: String, configured: Bool, editor: SourceEditor) -> some View {
        VStack(alignment: .leading, spacing: 8) {
        Button {
            withAnimation { openEditor = openEditor == editor ? nil : editor }
        } label: {
            HStack {
                Text(tr(title))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text(tr(configured ? "Key added" : "Not set up"))
                    .font(.subheadline)
                    .foregroundStyle(configured ? theme.accent : .secondary)
                Image(systemName: openEditor == editor ? "chevron.down" : "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .background(theme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(MHFlatButtonStyle())

        if openEditor == editor {
            SourceFields(editor: editor, theme: theme)
                .padding(.leading, 24)
                .overlay(alignment: .leading) { Rectangle().fill(.white.opacity(0.4)).frame(width: 3) }
        }
        }
    }
}

/// Invulvelden die onder de gekozen bron openklappen.
struct SourceFields: View {
    let editor: StreamingSourcesView.SourceEditor
    let theme: AppTheme
    @EnvironmentObject var sourcesStore: StreamingSourcesStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch editor {
            case .torbox: verifyRow(provider: "TorBox", key: $sourcesStore.torboxKey)
            case .realDebrid: verifyRow(provider: "Real-Debrid", key: $sourcesStore.realDebridKey)
            case .allDebrid: verifyRow(provider: "AllDebrid", key: $sourcesStore.allDebridKey)
            case .premiumize: verifyRow(provider: "Premiumize", key: $sourcesStore.premiumizeKey)
            case .offcloud: verifyRow(provider: "Offcloud", key: $sourcesStore.offcloudKey)
            case .easynews:
                plain("Username", $sourcesStore.easynewsUser)
                secret("Password", $sourcesStore.easynewsPass)
            case .plex: PlexLoginView()
            case .jellyfin: JellyfinLoginView()
            case .webdav: plain("https://...", $sourcesStore.webdavURL)
            }
        }
        .padding(.vertical, 8)
    }

    private func verifyRow(provider: String, key: Binding<String>) -> some View {
        let isVerifying = sourcesStore.verifyingProvider == provider
        let status = sourcesStore.verifyStatus[provider]

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                SecureField(tr("API key"), text: key)
                    .padding(14)
                    .background(theme.cardBackground)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.white.opacity(0.12), lineWidth: 1)
                    )

                Button {
                    Task { await sourcesStore.verifyKey(provider: provider, rawKey: key.wrappedValue) }
                } label: {
                    HStack(spacing: 6) {
                        if isVerifying {
                            ProgressView()
                                .scaleEffect(0.75)
                        }
                        Text(isVerifying ? tr("Verifying...") : tr("Verify"))
                            .font(.subheadline.weight(.semibold))
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 14)
                    .background(theme.cardBackground)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.white.opacity(0.12), lineWidth: 1)
                    )
                }
                .buttonStyle(MHFlatButtonStyle())
            }

            if let status, !status.isEmpty {
                Text(status)
                    .font(.caption)
                    .foregroundStyle(status == "Verified" ? .green : .red)
            }
        }
    }

    private func plain(_ hint: String, _ text: Binding<String>) -> some View {
        TextField(hint, text: text).autocorrectionDisabled().textInputAutocapitalization(.never)
    }

    private func secret(_ hint: String, _ text: Binding<String>) -> some View {
        SecureField(hint, text: text)
    }
}

struct SourceEditorSheet: View {
    let editor: StreamingSourcesView.SourceEditor
    let theme: AppTheme
    @EnvironmentObject var sourcesStore: StreamingSourcesStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch editor {
                    case .torbox:
                        fieldCard(label: "TorBox API Key", text: $sourcesStore.torboxKey, secure: true)
                    case .realDebrid:
                        fieldCard(label: "Real-Debrid API Key", text: $sourcesStore.realDebridKey, secure: true)
                    case .allDebrid:
                        fieldCard(label: "AllDebrid API Key", text: $sourcesStore.allDebridKey, secure: true)
                    case .premiumize:
                        fieldCard(label: "Premiumize API Key", text: $sourcesStore.premiumizeKey, secure: true)
                    case .offcloud:
                        fieldCard(label: "Offcloud API Key", text: $sourcesStore.offcloudKey, secure: true)
                    case .easynews:
                        fieldCard(label: "Easynews Username", text: $sourcesStore.easynewsUser, secure: false)
                        fieldCard(label: "Easynews Password", text: $sourcesStore.easynewsPass, secure: true)
                    case .plex:
                        fieldCard(label: "Plex Server URL", text: $sourcesStore.plexURL, secure: false)
                    case .jellyfin:
                        fieldCard(label: "Jellyfin / Emby Server URL", text: $sourcesStore.jellyfinURL, secure: false)
                    case .webdav:
                        fieldCard(label: "WebDAV Folder URL", text: $sourcesStore.webdavURL, secure: false)
                    }
                }
                .padding()
            }
            .background(MHBackground())
            .navigationTitle(editor.title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Done")) { dismiss() }
                        .foregroundStyle(theme.accent)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func fieldCard(label: String, text: Binding<String>, secure: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            if secure {
                SecureField("Plak hier...", text: text)
                    .padding(12)
                    .background(Color.white.opacity(0.06))
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                TextField(tr("https://..."), text: text)
                    .autocorrectionDisabled()
                    .padding(12)
                    .background(Color.white.opacity(0.06))
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(16)
        .background(theme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
```[span_1](start_span)[span_1](end_span)

### 2. `Sources/Shared/Services/StreamingSourcesStore.swift`
```swift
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
```[span_2](start_span)[span_2](end_span)

### 3. `Sources/Shared/Localization.swift`
Voeg alleen deze twee regels toe aan `table` (vlak voor `"""`):
```text
    Verify|Verifiëren
    Verifying...|Bezig met verifiëren...
```[span_3](start_span)[span_3](end_span)

*(Verificatie: na het vervangen van die drie bestanden in Xcode of je repo bouwt het project zonder nieuwe fouten op `StreamingSourcesStore` of `StreamingSourcesView`.)*

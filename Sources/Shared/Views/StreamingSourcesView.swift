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
```swift
import Foundation

/// Vertaalt een schermtekst naar de gekozen taal (Engels of Nederlands).
func tr(_ text: String) -> String {
    let dutch = (UserDefaults.standard.string(forKey: "appLanguage") ?? "nl") == "nl"
    guard let pair = mhTranslations[text] else { return text }
    return dutch ? pair.nl : pair.en
}

private let mhTranslations: [String: (en: String, nl: String)] = {
    let table = """
    Home|Home
    Open in VLC|Open in VLC
    VLC is not installed on this device.|VLC is niet geïnstalleerd op dit apparaat.
    You stopped at|Je was gestopt op
    Lossless audio|Lossless geluid
    Resume|Hervatten
    Watched films and episodes are sent to Trakt.|Bekeken films en afleveringen worden naar Trakt gestuurd.
    Watched films and episodes are sent to Simkl.|Bekeken films en afleveringen worden naar Simkl gestuurd.
    Go to this address on your phone and enter the code|Ga op je telefoon naar dit adres en vul de code in
    Sign-in failed. Try again.|Aanmelden mislukt. Probeer opnieuw.
    Disconnect|Ontkoppelen
    Enter PIN|Voer pincode in
    Set PIN|Pincode instellen
    Change PIN|Pincode wijzigen
    Remove PIN|Pincode verwijderen
    Spoiler shield|Spoilerschild
    Next episode|Volgende aflevering
    Couldn't load films and series.|Films en series laden mislukt.
    Couldn't load the cast.|Cast laden mislukt.
    Check your internet connection.|Controleer je internetverbinding.
    Try again|Opnieuw proberen
    en|nl
    Picture, audio and subtitles|Beeld, audio en ondertitels
    SPEED|SNELHEID
    No subtitles found in your language.|Geen ondertitels in jouw taal gevonden.
    Timing|Timing
    Show subtitles earlier|Ondertitels eerder tonen
    Show subtitles later|Ondertitels later tonen
    All|Alles
    KNOWN FOR|BEKEND VAN
    Directed by|Regie
    Your media servers|Jouw mediaservers
    Verbonden|Verbonden
    Trakt koppelen|Trakt koppelen
    Trakt beheren|Trakt beheren
    Simkl koppelen|Simkl koppelen
    Simkl beheren|Simkl beheren
    Full access|Volledige toegang
    Best available|Beste kwaliteit
    Offline|Offline
    actief|actief
    Picture|Afbeelding
    Annuleer|Annuleer
    Standaard profiel|Standaard profiel
    Als standaard|Als standaard
    Created by|Bedacht door
    Ratings and awards|Scores en prijzen
    Choose an episode to see streams|Kies een aflevering om streams te zien
    When on, subtitles for what you play are fetched from OpenSubtitles and shown over the video.|Als dit aan staat, worden ondertitels opgehaald bij OpenSubtitles en over het beeld getoond.
    This is how your subtitles will look.|Zo zien je ondertitels eruit.
    How the subtitles MediaHub shows look on this profile. These settings apply to all text subtitles in the MediaHub player.|Zo zien de ondertitels van MediaHub eruit op dit profiel. Dit geldt voor alle tekstondertitels in de MediaHub-speler.
    English|Engels
    Spanish|Spaans
    French|Frans
    German|Duits
    Italian|Italiaans
    Portuguese|Portugees
    Portuguese (Brazil)|Portugees (Brazilië)
    Dutch|Nederlands
    Polish|Pools
    Swedish|Zweeds
    Turkish|Turks
    Russian|Russisch
    Arabic|Arabisch
    Japanese|Japans
    Korean|Koreaans
    Chinese (Simplified)|Chinees (vereenvoudigd)
    Small|Klein
    Medium small|Iets kleiner
    Normal|Normaal
    Large|Groot
    Larger|Groter
    Huge|Enorm
    White|Wit
    Yellow|Geel
    Cyan|Cyaan
    Green|Groen
    None|Geen
    Thin|Dun
    Medium|Gemiddeld
    Thick|Dik
    Heavy|Zwaar
    Solid|Vol
    Bottom|Onderaan
    Higher|Hoger
    Highest|Hoogst
    Sign in with your opensubtitles.com account.|Log in met je account van opensubtitles.com.
    Sign in with a code. Nothing to type on the Apple TV.|Log in met een code. Niets typen op de Apple TV.
    Go to plex.tv/link and enter this code:|Ga naar plex.tv/link en vul deze code in:
    Sign in with Plex|Inloggen met Plex
    Could not reach Plex.|Plex niet bereikbaar.
    Connected|Verbonden
    No reachable Plex server found.|Geen bereikbare Plex-server gevonden.
    Address|Adres
    With its port, as you open it in a browser.|Met poort, zoals je het in een browser opent.
    Your Jellyfin or Emby username.|Je gebruikersnaam van Jellyfin of Emby.
    Only used to sign in. MediaHub keeps the server's sign-in key, not your password.|Alleen om in te loggen. MediaHub bewaart de sleutel van de server, niet je wachtwoord.
    Password (leave empty if none)|Wachtwoord (leeg als je er geen hebt)
    Add server|Server toevoegen
    Sign in failed. Check the address and your details.|Inloggen mislukt. Controleer het adres en je gegevens.
    On|Aan
    AetherEngine plays inside MediaHub. External players such as Infuse, VLC and Outplayer open the stream in their own app.|AetherEngine speelt direct binnen MediaHub. Externe spelers zoals Infuse, VLC en Outplayer openen de stream in hun eigen app.
    Choose a theme|Kies een thema
    Home rows and order|Startscherm rijen & volgorde
    Reset to default|Reset naar standaard
    No downloads yet|Nog geen downloads
    Films and episodes you save offline appear here.|Films en afleveringen die je offline opslaat verschijnen hier.
    Protect profiles with a PIN|Bescherm profielen met pincode
    Set a 4-digit PIN|Stel een 4-cijferige pincode in
    Save PIN|Pincode opslaan
    Use this code on your iPad or Apple TV to transfer profiles, settings and My List.|Gebruik deze code op je iPad of Apple TV om profielen, instellingen en My List over te zetten.
    This profile is protected with a PIN.|Dit profiel is beveiligd met een pincode.
    Trackers per profile|Trackers per profiel
    Not connected|Niet verbonden
    Sync your watch history and My List automatically with Trakt.|Synchroniseer je kijkgeschiedenis en My List automatisch met Trakt.
    Track films, series and anime with Simkl.|Houd films, series en anime bij via Simkl.
    This is your default profile|Dit is je standaard profiel
    Set as default profile|Instellen als standaard profiel
    Edit profile|Profiel bewerken
    Trailer cannot open|Trailer kan niet openen
    Install the YouTube app on your Apple TV.|Installeer de YouTube-app op je Apple TV.
    Fetching streams from your add-ons...|Streams ophalen uit je addons...
    No streams found. Check in Settings → Streaming sources that you entered a debrid API key or added your own Stremio add-on.|Geen streams gevonden. Controleer of je in Settings → Streaming sources een Debrid API-key hebt ingevuld of een eigen Stremio-addon hebt toegevoegd.
    External player not opened|Externe speler niet geopend
    Search films or series...|Films of series zoeken...
    Your list is still empty|Je lijst is nog leeg
    Tap + My List on a film or series to save it here.|Tik op + My List bij een film of serie om hem hier op te slaan.
    https://... or stremio://...|https://... of stremio://...
    Audio and subtitles|Audio en ondertitels
    OPENSUBTITLES ACCOUNT|OPENSUBTITLES-ACCOUNT
    Sign in with your opensubtitles.com account. You also need your own API key.|Log in met je account van opensubtitles.com. Je hebt ook een eigen API-sleutel nodig.
    Sign in|Inloggen
    Sign out|Uitloggen
    Username|Gebruikersnaam
    Password|Wachtwoord
    Sign in failed. Check your details and API key.|Inloggen mislukt. Controleer je gegevens en API-sleutel.
    SUBTITLES|ONDERTITELS
    SUBTITLE STYLE|STIJL ONDERTITELS
    LANGUAGE|TAAL
    Size|Grootte
    Colour|Kleur
    Outline|Rand
    Background|Achtergrond
    Position|Positie
    Key added|Sleutel toegevoegd
    Not set up|Niet ingesteld
    NOW SHOWING|NU TE ZIEN
    Off|Uit
    Search|Zoeken
    Discover|Ontdekken
    My List|Mijn lijst
    In My List|In mijn lijst
    Settings|Instellingen
    SETTINGS|INSTELLINGEN
    Play|Afspelen
    Details|Details
    Trailer|Trailer
    Mark as watched|Markeer als bekeken
    Watched|Bekeken
    CONTINUE WATCHING|VERDER KIJKEN
    Pick up where you left off|Ga verder waar je was
    COMING SOON|BINNENKORT
    New films|Nieuwe films
    BECAUSE YOU WATCHED|OMDAT JE KEEK NAAR
    TRENDING MOVIES|TRENDING FILMS
    POPULAR MOVIES|POPULAIRE FILMS
    Popular right now|Nu populair
    MORE LIKE THIS|MEER ZOALS DIT
    CAST|CAST
    Who's watching?|Wie kijkt er?
    Edit profiles|Profielen bewerken
    Done|Klaar
    Add profile|Profiel toevoegen
    New profile|Nieuw profiel
    Name|Naam
    Cancel|Annuleer
    Save|Opslaan
    Kids profile|Kids profiel
    Choose an avatar|Kies een icoontje
    Delete profile|Profiel verwijderen
    Switch profile|Van profiel wisselen
    Preferences|Voorkeuren
    Design|Thema
    Home rows|Startschermrijen
    Subtitles|Ondertitels
    Downloads|Downloads
    Profile protection|Profielbeveiliging
    Video player|Videospeler
    Streaming sources|Streamingbronnen
    Connected accounts|Gekoppelde accounts
    Link devices|Apparaten koppelen
    WATCHING|KIJKEN
    SOURCES AND ACCOUNTS|BRONNEN EN ACCOUNTS
    What to show|Wat tonen
    Hide anime|Anime verbergen
    Hide Indian cinema|Indiase films verbergen
    Hide talk, news and reality TV|Talkshows, nieuws en reality verbergen
    Hidden titles stay out of Home and Search. My List is not affected.|Verborgen titels blijven weg uit Home en Search. My List blijft onaangetast.
    Minimum rating|Minimale score
    Hide languages|Talen verbergen
    Playback|Afspelen
    Rotate the Home banner|Home-banner laten wisselen
    Trailer button|Trailerknop
    Shows a trailer button on the Home banner (opens YouTube).|Toont een trailerknop op de Home-banner (opent YouTube).
    Welcome screen|Welkomstscherm
    A short greeting with your name when you pick a profile.|Een korte begroeting met je naam wanneer je een profiel kiest.
    Always use the VLC player|Altijd de VLC-speler gebruiken
    For streams where the Apple player shows a black screen.|Voor streams waarbij de Apple-speler zwart beeld geeft.
    Language|Taal
    Automatic default profile|Automatisch standaard profiel
    Skip this screen when opening the app.|Sla dit scherm over bij het openen van de app.
    Verify|Verifiëren
    Verifying...|Bezig met verifiëren...
    """
    var result: [String: (en: String, nl: String)] = [:]
    for line in table.split(separator: "\n") {
        let p = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        guard p.count == 2 else { continue }
        result[p[0]] = (p[0], p[1])
        result[p[1]] = (p[0], p[1])
    }
    return result
}()
```[span_3](start_span)[span_3](end_span)

### Snel vervangen en controleren
1. Plak de drie bestanden over de bestaande bestanden in je repo/Xcode (of gebruik ze voor je GitHub Actions-commit)[span_4](start_span)[span_4](end_span)[span_5](start_span)[span_5](end_span)[span_6](start_span)[span_6](end_span)[span_7](start_span)[span_7](end_span).
2. Bouw het project opnieuw (er mogen geen compileerfouten op `StreamingSourcesStore`, `StreamingSourcesView` of `tr(...)` staan).
3. Open **Streamingbronnen** op het apparaat en controleer of de **Verifiëren**-knop (NL) / **Verify**-knop (EN) bij elke debrid-tab verschijnt[span_8](start_span)[span_8](end_span)[span_9](start_span)[span_9](end_span).

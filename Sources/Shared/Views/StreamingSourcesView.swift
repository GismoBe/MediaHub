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

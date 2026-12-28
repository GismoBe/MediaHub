import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var hubStore: MediaHubStore
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("defaultVideoPlayer") private var defaultPlayerRaw: String = VideoPlayerType.aetherEngine.rawValue
    @AppStorage("preferredQuality") private var preferredQuality: String = "Best available"
    @AppStorage("subtitlesLanguage") private var subtitlesLanguage: String = "Off"
    @AppStorage("profilePinEnabled") private var profilePinEnabled: Bool = false

    private var theme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .mediaHub
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                // Profielkaart bovenaan
                NavigationLink {
                    SwitchProfileView()
                } label: {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Color(hex: hubStore.activeProfile.avatarColorHex))
                                .frame(width: 52, height: 52)
                            Text(ProfileAvatarStore.emoji(for: hubStore.activeProfile.id, fallbackName: hubStore.activeProfile.name))
                                .font(.title2)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(hubStore.activeProfile.name)
                                .font(.headline)
                                .foregroundStyle(.white)
                            Text(hubStore.activeProfile.isKids ? "Kids Profile" : "MediaHub · Full Access")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(16)
                    .background(theme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)

                // WATCHING
                MHSectionHeader(title: "Watching")

                NavigationLink {
                    PreferencesView()
                } label: {
                    MHCardRow(icon: "slider.horizontal.3", title: "Preferences", value: preferredQuality, theme: theme)
                }
                .buttonStyle(.plain)

                NavigationLink {
                    DesignView()
                } label: {
                    MHCardRow(icon: "paintpalette", title: "Design", value: theme.rawValue, theme: theme)
                }
                .buttonStyle(.plain)

                NavigationLink {
                    HomeRowsView()
                } label: {
                    MHCardRow(icon: "list.bullet.rectangle", title: "Home rows", value: "\(hubStore.homeRows.filter { $0.isEnabled }.count) active", theme: theme)
                }
                .buttonStyle(.plain)

                NavigationLink {
                    SubtitlesSettingsView()
                } label: {
                    MHCardRow(icon: "captions.bubble", title: "Subtitles", value: subtitlesLanguage, theme: theme)
                }
                .buttonStyle(.plain)

                NavigationLink {
            struct
                    ()
                } label: {
                    MHCardRow(icon: "arrow.down.circle", title: "Downloads", value: "Offline", theme: theme)
                }
                .buttonStyle(.plain)

                NavigationLink {
                    SwitchProfileView()
                } label: {
                    MHCardRow(icon: "person.2", title: "Switch profile", value: hubStore.activeProfile.name, theme: theme)
                }
                .buttonStyle(.plain)

                NavigationLink {
                    ProfileProtectionView()
                } label: {
                    MHCardRow(icon: "lock.shield", title: "Profile protection", value: profilePinEnabled ? "Aan" : "Uit", theme: theme)
                }
                .buttonStyle(.plain)

                // PLAYBACK
                MHSectionHeader(title: "Playback")

                NavigationLink {
    ExternalPlayerView()
} label: {
    MHCardRow(
        icon: "play.rectangle.on.rectangle",
        title: "Videospeler",
        value: defaultPlayerRaw == VideoPlayerType.aetherEngine.rawValue
            ? "Intern · AetherEngine"
            : "Extern · \(defaultPlayerRaw)",
        theme: theme
    )
}
.buttonStyle(.plain)

                // SOURCES AND ACCOUNTS
                MHSectionHeader(title: "Sources and accounts")

                NavigationLink {
                    StreamingSourcesView()
                } label: {
                    MHCardRow(icon: "server.rack", title: "Streaming sources", value: "Debrid & Addons", theme: theme)
                }
                .buttonStyle(.plain)

                NavigationLink {
                    ConnectedAccountsView()
                } label: {
                    MHCardRow(icon: "link", title: "Connected accounts", value: "Trakt / Simkl", theme: theme)
                }
                .buttonStyle(.plain)

                NavigationLink {
                    LinkDevicesView()
                } label: {
                    MHCardRow(icon: "rectangle.connected.to.line.below", title: "Link devices", value: "Sync", theme: theme)
                }
                .buttonStyle(.plain)
            }
            .padding()
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Settings")
    }
}

struct ExternalPlayerView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("defaultVideoPlayer") private var defaultPlayerRaw: String = VideoPlayerType.aetherEngine.rawValue

    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }
    private let columns = [GridItem(.adaptive(minimum: 120), spacing: 10)]

    private var externalPlayers: [VideoPlayerType] {
        VideoPlayerType.allCases.filter { $0 != .aetherEngine }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                MHSectionHeader(title: "Intern (In-app)")

                let isInternalSelected = defaultPlayerRaw == VideoPlayerType.aetherEngine.rawValue
                Button {
                    defaultPlayerRaw = VideoPlayerType.aetherEngine.rawValue
                } label: {
                    HStack {
                        Image(systemName: "play.circle.fill")
                        Text(VideoPlayerType.aetherEngine.rawValue)
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        if isInternalSelected {
                            Image(systemName: "checkmark.circle.fill")
                        }
                    }
                    .padding(14)
                    .background(isInternalSelected ? theme.accent : theme.cardBackground)
                    .foregroundStyle(isInternalSelected ? Color.black : Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)

                MHSectionHeader(title: "Extern (Andere app)")

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(externalPlayers, id: \.rawValue) { player in
                        let isSelected = defaultPlayerRaw == player.rawValue
                        Button {
                            defaultPlayerRaw = player.rawValue
                        } label: {
                            Text(player.rawValue)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .padding(.horizontal, 12)
                                .background(isSelected ? theme.accent : theme.cardBackground)
                                .foregroundStyle(isSelected ? Color.black : Color.white)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule()
                                        .stroke(isSelected ? Color.clear : Color.white.opacity(0.1), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Text("AetherEngine speelt direct binnen MediaHub. Externe spelers zoals Infuse, VLC en Outplayer openen de stream in hun eigen app.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
            .padding()
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Videospeler")
    }
}

    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    private let columns = [
        GridItem(.adaptive(minimum: 110), spacing: 10)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                MHSectionHeader(title: "Play in another app")

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(Array(VideoPlayerType.allCases), id: \.rawValue) { player in
                        let isSelected = defaultPlayerRaw == player.rawValue
                        Button {
                            defaultPlayerRaw = player.rawValue
                        } label: {
                            Text(player.rawValue)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .padding(.horizontal, 12)
                                .background(isSelected ? theme.accent : theme.cardBackground)
                                .foregroundStyle(isSelected ? Color.black : Color.white)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule()
                                        .stroke(isSelected ? Color.clear : Color.white.opacity(0.1), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Text("Opent streams in Infuse, VLC, Outplayer of de Native speler in plaats van de ingebouwde speler. De externe app speelt de video af, waardoor voortgang en ondertiteling door die app zelf worden bijgehouden.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
            .padding()
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Externe speler")
    }
}

struct PreferencesView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("preferredQuality") private var preferredQuality: String = "Best available"
    @AppStorage("subtitlesLanguage") private var subtitlesLanguage: String = "Off"
    @AppStorage("rotateHomeBanner") private var rotateHomeBanner: Bool = true
    @AppStorage("playTrailers") private var playTrailers: Bool = false
    @AppStorage("showWelcomeScreen") private var showWelcomeScreen: Bool = true
    @AppStorage("alwaysUseVLC") private var alwaysUseVLC: Bool = false
    @AppStorage("softwareVideoDecoding") private var softwareVideoDecoding: Bool = false
    @AppStorage("nightModeAudio") private var nightModeAudio: Bool = false
    @AppStorage("shareUsageReports") private var shareUsageReports: Bool = false
    @AppStorage("kidsModeDefault") private var kidsModeDefault: Bool = false
    @AppStorage("hideAnime") private var hideAnime: Bool = false
    @AppStorage("hideIndianCinema") private var hideIndianCinema: Bool = false
    @AppStorage("hideTalkNewsReality") private var hideTalkNewsReality: Bool = false
    @AppStorage("minImdbRating") private var minImdbRating: Double = 0.0
    @AppStorage("hiddenLanguages") private var hiddenLanguagesRaw: String = ""

    private let qualities = ["Best available", "1080p", "720p"]
    private let languages = ["Off", "Nederlands", "English", "Français"]
    private let ratingOptions: [(String, Double)] = [
        ("Any", 0.0),
        ("5+", 5.0),
        ("6+", 6.0),
        ("7+", 7.0)
    ]
    private let allHideLanguages = [
        "Japanese", "Korean", "Chinese", "Thai",
        "Turkish", "Spanish", "Portuguese", "French",
        "German", "Italian", "Russian", "Arabic"
    ]

    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    private var hiddenLanguagesSet: Set<String> {
        Set(hiddenLanguagesRaw.split(separator: ",").map { String($0) })
    }

    private func toggleLanguage(_ lang: String) {
        var set = hiddenLanguagesSet
        if set.contains(lang) {
            set.remove(lang)
        } else {
            set.insert(lang)
        }
        hiddenLanguagesRaw = set.sorted().joined(separator: ",")
    }

    private let chipColumns = [
        GridItem(.adaptive(minimum: 90), spacing: 8)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                MHSectionHeader(title: "What to show")

                VStack(spacing: 14) {
                    Toggle("Kids profile", isOn: $kidsModeDefault)
                        .tint(theme.accent)
                    Divider().overlay(Color.white.opacity(0.08))
                    Toggle("Hide anime", isOn: $hideAnime)
                        .tint(theme.accent)
                    Divider().overlay(Color.white.opacity(0.08))
                    Toggle("Hide Indian cinema", isOn: $hideIndianCinema)
                        .tint(theme.accent)
                    Divider().overlay(Color.white.opacity(0.08))
                    Toggle("Hide talk, news and reality TV", isOn: $hideTalkNewsReality)
                        .tint(theme.accent)
                }
                .foregroundStyle(.white)
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                Text("Verborgen titels blijven weg uit Home en Search. My List blijft onaangetast.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)

                MHSectionHeader(title: "Minimum rating")

                HStack(spacing: 8) {
                    ForEach(ratingOptions, id: \.1) { option in
                        let isSelected = minImdbRating == option.1
                        Button {
                            minImdbRating = option.1
                        } label: {
                            Text(option.0)
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(isSelected ? theme.accent : theme.cardBackground)
                                .foregroundStyle(isSelected ? Color.black : Color.white)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                }

                MHSectionHeader(title: "Hide languages")

                LazyVGrid(columns: chipColumns, spacing: 8) {
                    ForEach(allHideLanguages, id: \.self) { lang in
                        let isHidden = hiddenLanguagesSet.contains(lang)
                        Button {
                            toggleLanguage(lang)
                        } label: {
                            Text(lang)
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(isHidden ? theme.accent : theme.cardBackground)
                                .foregroundStyle(isHidden ? Color.black : Color.white)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                MHSectionHeader(title: "Playback")

                HStack(spacing: 8) {
                    ForEach(qualities, id: \.self) { q in
                        let isSelected = preferredQuality == q
                        Button {
                            preferredQuality = q
                        } label: {
                            Text(q)
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(isSelected ? theme.accent : theme.cardBackground)
                                .foregroundStyle(isSelected ? Color.black : Color.white)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                }

                VStack(spacing: 14) {
                    Toggle("Rotate the Home banner", isOn: $rotateHomeBanner)
                        .tint(theme.accent)

                    Divider().overlay(Color.white.opacity(0.08))

                    Toggle(isOn: $playTrailers) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Play trailers")
                            Text("Speelt rustig een trailer achter de Home-banner.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(theme.accent)

                    Divider().overlay(Color.white.opacity(0.08))

                    Toggle(isOn: $showWelcomeScreen) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Welcome screen")
                            Text("Een korte begroeting met je naam wanneer je een profiel kiest.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(theme.accent)

                    Divider().overlay(Color.white.opacity(0.08))

                    Toggle(isOn: $nightModeAudio) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Night mode")
                            Text("Verzacht luide effecten en maakt stemmen duidelijker bij laag volume.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(theme.accent)

                    Divider().overlay(Color.white.opacity(0.08))

                    Toggle(isOn: $alwaysUseVLC) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Always use the VLC player")
                            Text("Voor streams waarbij de Apple-speler zwart beeld geeft.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(theme.accent)

                    Divider().overlay(Color.white.opacity(0.08))

                    Toggle(isOn: $softwareVideoDecoding) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Software video decoding")
                            Text("Gebruikt de processor voor beeld als het geluid wel speelt maar het beeld zwart blijft.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(theme.accent)

                    Divider().overlay(Color.white.opacity(0.08))

                    Toggle("Share usage reports", isOn: $shareUsageReports)
                        .tint(theme.accent)

                    Divider().overlay(Color.white.opacity(0.08))

                    HStack {
                        Text("Ondertiteling")
                            .foregroundStyle(.white)
                        Spacer()
                        Picker("Ondertiteling", selection: $subtitlesLanguage) {
                            ForEach(languages, id: \.self) { lang in Text(lang).tag(lang) }
                        }
                        .tint(theme.accent)
                    }
                }
                .foregroundStyle(.white)
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .padding()
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Preferences")
    }
}

struct DesignView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    private var currentTheme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                MHSectionHeader(title: "Kies een thema")

                ForEach(AppTheme.allCases) { item in
                    Button {
                        appThemeRaw = item.rawValue
                    } label: {
                        HStack(spacing: 14) {
                            // Mini preview-kaartje zoals in Auroa
                            ZStack(alignment: .bottomLeading) {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(item.background)
                                    .frame(width: 56, height: 38)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(Color.white.opacity(0.15), lineWidth: 1)
                                    )
                                HStack(spacing: 4) {
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(item.cardBackground)
                                        .frame(width: 24, height: 14)
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(item.accent)
                                        .frame(width: 14, height: 14)
                                }
                                .padding(6)
                            }

                            Text(item.rawValue)
                                .font(.body.weight(.medium))
                                .foregroundStyle(.white)
                            Spacer()
                            if appThemeRaw == item.rawValue {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(currentTheme.accent)
                            }
                        }
                        .padding(14)
                        .background(currentTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(appThemeRaw == item.rawValue ? currentTheme.accent : Color.clear, lineWidth: 1.5)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
        }
        .background(currentTheme.background.ignoresSafeArea())
        .navigationTitle("Design")
    }
}

struct HomeRowsView: View {
    @EnvironmentObject var hubStore: MediaHubStore
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    private func moveUp(_ index: Int) {
        guard index > 0 else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            hubStore.homeRows.swapAt(index, index - 1)
        }
    }

    private func moveDown(_ index: Int) {
        guard index < hubStore.homeRows.count - 1 else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            hubStore.homeRows.swapAt(index, index + 1)
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                MHSectionHeader(title: "Startscherm rijen & volgorde")

                ForEach(hubStore.homeRows.indices, id: \.self) { index in
                    HStack(spacing: 12) {
                        VStack(spacing: 6) {
                            Button {
                                moveUp(index)
                            } label: {
                                Image(systemName: "arrow.up")
                                    .font(.caption.bold())
                                    .foregroundStyle(index == 0 ? .secondary.opacity(0.4) : theme.accent)
                            }
                            .buttonStyle(.plain)
                            .disabled(index == 0)

                            Button {
                                moveDown(index)
                            } label: {
                                Image(systemName: "arrow.down")
                                    .font(.caption.bold())
                                    .foregroundStyle(index == hubStore.homeRows.count - 1 ? .secondary.opacity(0.4) : theme.accent)
                            }
                            .buttonStyle(.plain)
                            .disabled(index == hubStore.homeRows.count - 1)
                        }

                        Toggle(hubStore.homeRows[index].title, isOn: $hubStore.homeRows[index].isEnabled)
                            .tint(theme.accent)
                            .foregroundStyle(.white)
                    }
                    .padding(16)
                    .background(theme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                Button {
                    hubStore.resetHomeRows()
                } label: {
                    Text("Reset naar standaard")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.accent)
                        .frame(maxWidth: .infinity)
                        .padding(14)
                        .background(theme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
            }
            .padding()
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Home rows")
    }
}

struct SubtitlesSettingsView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("subtitlesLanguage") private var subtitlesLanguage: String = "Off"
    @AppStorage("useOpenSubtitlesAddon") private var useOpenSubtitlesAddon: Bool = true
    @AppStorage("openSubtitlesApiKey") private var openSubtitlesApiKey: String = ""

    private let languages = ["Off", "Nederlands", "English", "Français", "Deutsch", "Español"]
    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                MHSectionHeader(title: "Standaard taal")

                VStack(alignment: .leading, spacing: 8) {
                    Picker("Ondertiteltaal", selection: $subtitlesLanguage) {
                        ForEach(languages, id: \.self) { lang in
                            Text(lang).tag(lang)
                        }
                    }
                    #if os(tvOS)
                    .pickerStyle(.inline)
                    #else
                    .pickerStyle(.menu)
                    #endif
                    .tint(theme.accent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                MHSectionHeader(title: "OpenSubtitles")

                VStack(alignment: .leading, spacing: 12) {
                    Toggle("OpenSubtitles v3 (Stremio addon)", isOn: $useOpenSubtitlesAddon)
                        .tint(theme.accent)
                        .foregroundStyle(.white)

                    Divider().overlay(Color.white.opacity(0.08))

                    Text("OpenSubtitles API-key (optioneel)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    SecureField("Plak API-key voor hogere limieten", text: $openSubtitlesApiKey)
                        .padding(10)
                        .background(Color.white.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .padding()
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Subtitles")
    }
}

struct DownloadsView: View {
    @StateObject private var downloadManager = DownloadManager.shared
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    private var downloadedList: [String] {
        Array(downloadManager.downloadedURLs).sorted()
    }

    var body: some View {
        ScrollView {
            if downloadedList.isEmpty {
                VStack(spacing: 14) {
                    Spacer(minLength: 100)
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 48))
                        .foregroundStyle(theme.accent.opacity(0.8))
                    Text("Nog geen downloads")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("Films en afleveringen die je offline opslaat verschijnen hier.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
                .frame(maxWidth: .infinity)
            } else {
                VStack(spacing: 10) {
                    ForEach(downloadedList, id: \.self) { urlString in
                        let localURL = downloadManager.localFileURL(for: urlString)
                        HStack(spacing: 12) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(localURL?.lastPathComponent ?? "Offline video")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text("Beschikbaar offline")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(14)
                        .background(theme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }
                .padding()
            }
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Downloads")
    }
}
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "arrow.down.circle")
                .font(.system(size: 48))
                .foregroundStyle(theme.accent.opacity(0.8))
            Text("Nog geen downloads")
                .font(.headline)
                .foregroundStyle(.white)
            Text("Films en afleveringen die je offline opslaat verschijnen hier.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Downloads")
    }
}

struct ProfileProtectionView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("profilePinEnabled") private var profilePinEnabled: Bool = false
    @AppStorage("profilePinCode") private var profilePinCode: String = ""
    @State private var pinInput: String = ""
    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                MHSectionHeader(title: "Pincode-beveiliging")

                VStack(alignment: .leading, spacing: 14) {
                    Toggle("Bescherm profielen met pincode", isOn: $profilePinEnabled)
                        .tint(theme.accent)
                        .foregroundStyle(.white)

                    if profilePinEnabled {
                        Divider().overlay(Color.white.opacity(0.08))

                        Text("Stel een 4-cijferige pincode in")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)

                        SecureField("Bijv. 1234", text: $pinInput)
                            .keyboardType(.numberPad)
                            .padding(10)
                            .background(Color.white.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(.white)

                        Button {
                            let cleaned = String(pinInput.filter { $0.isNumber }.prefix(4))
                            if cleaned.count == 4 {
                                profilePinCode = cleaned
                                pinInput = ""
                            }
                        } label: {
                            Text(profilePinCode.isEmpty ? "Pincode opslaan" : "Pincode wijzigen")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(theme.accent)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)

                        if !profilePinCode.isEmpty {
                            Text("Status: pincode ingesteld")
                                .font(.caption)
                                .foregroundStyle(theme.accent)
                        }
                    }
                }
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .padding()
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Profile protection")
    }
}

struct LinkDevicesView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @State private var syncCode: String = ""
    @State private var generatedCode: String = String(Int.random(in: 100000...999999))
    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                MHSectionHeader(title: "Send from this device")

                VStack(alignment: .leading, spacing: 10) {
                    Text("Gebruik deze code op je iPad of Apple TV om profielen, instellingen en My List over te zetten.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Text(generatedCode)
                        .font(.system(size: 32, weight: .bold, design: .monospaced))
                        .foregroundStyle(theme.accent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.white.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                    Button("Nieuwe code maken") {
                        generatedCode = String(Int.random(in: 100000...999999))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.accent)
                }
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                MHSectionHeader(title: "Get from another device")

                VStack(alignment: .leading, spacing: 10) {
                    TextField("Voer 6-cijferige code in", text: $syncCode)
                        .keyboardType(.numberPad)
                        .padding(10)
                        .background(Color.white.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .foregroundStyle(.white)

                    Button {
                        syncCode = ""
                    } label: {
                        Text("Koppel apparaat")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(theme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .padding()
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Link devices")
    }
}

struct UnusedStreamingSourcesView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue

    // Debrid API keys
    @AppStorage("realDebridApiKey") private var realDebridKey: String = ""
    @AppStorage("torBoxApiKey") private var torBoxKey: String = ""
    @AppStorage("allDebridApiKey") private var allDebridKey: String = ""
    @AppStorage("premiumizeApiKey") private var premiumizeKey: String = ""
    @AppStorage("easynewsCredentials") private var easynewsKey: String = ""

    // Eigen media servers
    @AppStorage("plexServerUrl") private var plexUrl: String = ""
    @AppStorage("jellyfinServerUrl") private var jellyfinUrl: String = ""
    @AppStorage("webDavUrl") private var webDavUrl: String = ""

    // Ingebouwde add-ons
    @AppStorage("addonTorrentio") private var addonTorrentio: Bool = true
    @AppStorage("addonComet") private var addonComet: Bool = true
    @AppStorage("addonMediaFusion") private var addonMediaFusion: Bool = false
    @AppStorage("addonEasynews") private var addonEasynews: Bool = false
    @AppStorage("addonTorrentsDB") private var addonTorrentsDB: Bool = false
    @AppStorage("addonPeerflix") private var addonPeerflix: Bool = false

    // Eigen Stremio add-ons (komma-gescheiden URL's)
    @AppStorage("customStremioAddons") private var customAddonsRaw: String = ""
    @State private var newAddonUrl: String = ""

    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    private var customAddons: [String] {
        customAddonsRaw.split(separator: "\n").map { String($0) }.filter { !$0.isEmpty }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                // Debrid-accounts
                MHSectionHeader(title: "Debrid accounts")

                VStack(spacing: 12) {
                    DebridKeyRow(title: "Real-Debrid", key: $realDebridKey, theme: theme)
                    Divider().overlay(Color.white.opacity(0.08))
                    DebridKeyRow(title: "TorBox", key: $torBoxKey, theme: theme)
                    Divider().overlay(Color.white.opacity(0.08))
                    DebridKeyRow(title: "AllDebrid", key: $allDebridKey, theme: theme)
                    Divider().overlay(Color.white.opacity(0.08))
                    DebridKeyRow(title: "Premiumize", key: $premiumizeKey, theme: theme)
                    Divider().overlay(Color.white.opacity(0.08))
                    DebridKeyRow(title: "Easynews", key: $easynewsKey, theme: theme)
                }
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // Media servers
                MHSectionHeader(title: "Your media servers")

                VStack(spacing: 12) {
                    ServerFieldRow(title: "Plex", placeholder: "http://192.168.1.x:32400", text: $plexUrl)
                    Divider().overlay(Color.white.opacity(0.08))
                    ServerFieldRow(title: "Jellyfin / Emby", placeholder: "http://192.168.1.x:8096", text: $jellyfinUrl)
                    Divider().overlay(Color.white.opacity(0.08))
                    ServerFieldRow(title: "WebDAV folder", placeholder: "https://server/webdav", text: $webDavUrl)
                }
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // Built-in add-ons
                MHSectionHeader(title: "Built-in add-ons")

                VStack(spacing: 14) {
                    Toggle("Torrentio", isOn: $addonTorrentio).tint(theme.accent)
                    Divider().overlay(Color.white.opacity(0.08))
                    Toggle("Comet", isOn: $addonComet).tint(theme.accent)
                    Divider().overlay(Color.white.opacity(0.08))
                    Toggle("MediaFusion", isOn: $addonMediaFusion).tint(theme.accent)
                    Divider().overlay(Color.white.opacity(0.08))
                    Toggle("Easynews", isOn: $addonEasynews).tint(theme.accent)
                    Divider().overlay(Color.white.opacity(0.08))
                    Toggle("TorrentsDB", isOn: $addonTorrentsDB).tint(theme.accent)
                    Divider().overlay(Color.white.opacity(0.08))
                    Toggle("Peerflix", isOn: $addonPeerflix).tint(theme.accent)
                }
                .foregroundStyle(.white)
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // Eigen Stremio add-ons
                MHSectionHeader(title: "Your add-ons")

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        TextField("Plak Stremio manifest.json URL", text: $newAddonUrl)
                            .padding(10)
                            .background(Color.white.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(.white)

                        Button {
                            let trimmed = newAddonUrl.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            var list = customAddons
                            list.append(trimmed)
                            customAddonsRaw = list.joined(separator: "\n")
                            newAddonUrl = ""
                        } label: {
                            Image(systemName: "plus")
                                .font(.body.bold())
                                .foregroundStyle(.black)
                                .frame(width: 40, height: 40)
                                .background(theme.accent)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }

                    ForEach(customAddons, id: \.self) { addon in
                        HStack {
                            Text(addon)
                                .font(.caption)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Spacer()
                            Button(role: .destructive) {
                                let filtered = customAddons.filter { $0 != addon }
                                customAddonsRaw = filtered.joined(separator: "\n")
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption)
                                    .foregroundStyle(.red.opacity(0.85))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .padding()
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Streaming sources")
    }
}

private struct DebridKeyRow: View {
    let title: String
    @Binding var key: String
    let theme: AppTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                Spacer()
                Text(key.isEmpty ? "Niet ingesteld" : "Actief")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(key.isEmpty ? .secondary : theme.accent)
            }
            SecureField("Plak API-key", text: $key)
                .padding(10)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .foregroundStyle(.white)
        }
    }
}

private struct ServerFieldRow: View {
    let title: String
    let placeholder: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white)
            TextField(placeholder, text: $text)
                .padding(10)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .foregroundStyle(.white)
        }
    }
}

struct SwitchProfileView: View {
    @EnvironmentObject var hubStore: MediaHubStore
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("profilePinEnabled") private var profilePinEnabled: Bool = false
    @AppStorage("profilePinCode") private var profilePinCode: String = ""

    @State private var showAddProfile = false
    @State private var newName = ""
    @State private var newIsKids = false
    @State private var selectedColorHex = "#2DD4BF"

    @State private var pendingProfileId: String?
    @State private var showPinPrompt = false
    @State private var pinAttempt = ""
    @State private var pinError = false

    private let colorOptions = ["#2DD4BF", "#38BDF8", "#F59E0B", "#FB7185", "#A78BFA", "#34D399"]
    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                MHSectionHeader(title: "Who's watching?")

                ForEach(hubStore.profiles) { profile in
                    HStack(spacing: 14) {
                        Button {
                            if profilePinEnabled && !profilePinCode.isEmpty && hubStore.activeProfileId != profile.id {
                                pendingProfileId = profile.id
                                pinAttempt = ""
                                pinError = false
                                showPinPrompt = true
                            } else {
                                hubStore.activeProfileId = profile.id
                            }
                        } label: {
                            HStack(spacing: 14) {
                                Circle()
                                    .fill(Color(hex: profile.avatarColorHex))
                                    .frame(width: 44, height: 44)
                                    .overlay(
                                        Text(ProfileAvatarStore.emoji(for: profile.id, fallbackName: profile.name))
                                            .font(.title3)
                                    )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(profile.name)
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(.white)
                                    Text(profile.isKids ? "Kids" : "Standard")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if hubStore.activeProfileId == profile.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(theme.accent)
                                }
                            }
                        }
                        .buttonStyle(.plain)

                        if hubStore.profiles.count > 1 {
                            Button(role: .destructive) {
                                hubStore.deleteProfile(profile)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.subheadline)
                                    .foregroundStyle(.red.opacity(0.85))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                    .background(theme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                if showAddProfile {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Nieuw profiel")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)

                        TextField("Naam", text: $newName)
                            .padding(10)
                            .background(Color.white.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(.white)

                        HStack(spacing: 10) {
                            ForEach(colorOptions, id: \.self) { hex in
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 28, height: 28)
                                    .overlay(
                                        Circle()
                                            .stroke(Color.white, lineWidth: selectedColorHex == hex ? 2 : 0)
                                    )
                                    .onTapGesture {
                                        selectedColorHex = hex
                                    }
                            }
                        }

                        Toggle("Kids profiel", isOn: $newIsKids)
                            .tint(theme.accent)
                            .foregroundStyle(.white)

                        HStack(spacing: 10) {
                            Button("Annuleer") {
                                showAddProfile = false
                                newName = ""
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color.white.opacity(0.1))
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10))

                            Button("Opslaan") {
                                hubStore.addProfile(name: newName, colorHex: selectedColorHex, isKids: newIsKids)
                                showAddProfile = false
                                newName = ""
                                newIsKids = false
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(theme.accent)
                            .foregroundStyle(.black)
                            .font(.subheadline.weight(.semibold))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                    .padding(16)
                    .background(theme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .padding(.top, 6)
                } else {
                    Button {
                        showAddProfile = true
                    } label: {
                        Label("Profiel toevoegen", systemImage: "plus.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(theme.accent)
                            .frame(maxWidth: .infinity)
                            .padding(14)
                            .background(theme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 6)
                }
            }
            .padding()
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Switch profile")
        .alert("Voer pincode in", isPresented: $showPinPrompt) {
            SecureField("4 cijfers", text: $pinAttempt)
            Button("Annuleer", role: .cancel) {
                pendingProfileId = nil
            }
            Button("Bevestig") {
                if pinAttempt == profilePinCode, let id = pendingProfileId {
                    hubStore.activeProfileId = id
                    pendingProfileId = nil
                } else {
                    pinError = true
                }
            }
        } message: {
            Text(pinError ? "Verkeerde pincode. Probeer opnieuw." : "Dit profiel is beveiligd met een pincode.")
        }
    }
}

struct ConnectedAccountsView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("traktToken") private var traktToken: String = ""
    @AppStorage("simklToken") private var simklToken: String = ""
    @State private var showTraktSheet = false
    @State private var showSimklSheet = false
    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                MHSectionHeader(title: "Trackers per profiel")

                // Trakt kaart
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Trakt")
                            .font(.headline)
                            .foregroundStyle(.white)
                        Spacer()
                        Text(traktToken.isEmpty ? "Niet verbonden" : "Verbonden")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(traktToken.isEmpty ? .secondary : theme.accent)
                    }
                    Text("Synchroniseer je kijkgeschiedenis en My List automatisch met Trakt.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button {
                        showTraktSheet = true
                    } label: {
                        Text(traktToken.isEmpty ? "Connect Trakt" : "Manage Trakt")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(traktToken.isEmpty ? .black : .white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(traktToken.isEmpty ? theme.accent : Color.white.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // Simkl kaart
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Simkl")
                            .font(.headline)
                            .foregroundStyle(.white)
                        Spacer()
                        Text(simklToken.isEmpty ? "Niet verbonden" : "Verbonden")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(simklToken.isEmpty ? .secondary : theme.accent)
                    }
                    Text("Houd films, series en anime bij via Simkl.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button {
                        showSimklSheet = true
                    } label: {
                        Text(simklToken.isEmpty ? "Connect Simkl" : "Manage Simkl")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(simklToken.isEmpty ? .black : .white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(simklToken.isEmpty ? theme.accent : Color.white.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .padding()
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Connected accounts")
        .alert("Trakt API Token", isPresented: $showTraktSheet) {
            SecureField("Plak Trakt token", text: $traktToken)
            Button("Klaar") {}
        }
        .alert("Simkl API Token", isPresented: $showSimklSheet) {
            SecureField("Plak Simkl token", text: $simklToken)
            Button("Klaar") {}
        }
    }
}

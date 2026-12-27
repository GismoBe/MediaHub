import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var hubStore: MediaHubStore
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("defaultVideoPlayer") private var defaultPlayerRaw: String = VideoPlayerType.aetherEngine.rawValue
    @AppStorage("preferredQuality") private var preferredQuality: String = "Best available"
    @AppStorage("subtitlesLanguage") private var subtitlesLanguage: String = "Off"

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
                                .fill(Color(hex: hubStore.activeProfile.avatarColorHex).opacity(0.25))
                                .frame(width: 52, height: 52)
                            Text(String(hubStore.activeProfile.name.prefix(1)).uppercased())
                                .font(.title2.bold())
                                .foregroundStyle(Color(hex: hubStore.activeProfile.avatarColorHex))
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
                    SwitchProfileView()
                } label: {
                    MHCardRow(icon: "person.2", title: "Switch profile", value: hubStore.activeProfile.name, theme: theme)
                }
                .buttonStyle(.plain)

                // PLAYBACK
                MHSectionHeader(title: "Playback")

                NavigationLink {
                    PreferencesView()
                } label: {
                    MHCardRow(icon: "play.rectangle.on.rectangle", title: "Default player", value: defaultPlayerRaw, theme: theme)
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
            }
            .padding()
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Settings")
    }
}

struct PreferencesView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("defaultVideoPlayer") private var defaultPlayerRaw: String = VideoPlayerType.aetherEngine.rawValue
    @AppStorage("preferredQuality") private var preferredQuality: String = "Best available"
    @AppStorage("subtitlesLanguage") private var subtitlesLanguage: String = "Off"
    @AppStorage("rotateHomeBanner") private var rotateHomeBanner: Bool = true
    @AppStorage("playTrailers") private var playTrailers: Bool = false
    @AppStorage("hideAnime") private var hideAnime: Bool = false
    @AppStorage("minImdbRating") private var minImdbRating: Double = 0.0

    private let qualities = ["Best available", "4K", "1080p", "720p"]
    private let languages = ["Off", "Nederlands", "English", "Français"]

    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                MHSectionHeader(title: "Play in app")

                VStack(alignment: .leading, spacing: 8) {
                    Text("Standaard videospeler")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                    Picker("Standaard videospeler", selection: $defaultPlayerRaw) {
                        ForEach(Array(VideoPlayerType.allCases), id: \.rawValue) { player in
                            Text(player.rawValue).tag(player.rawValue)
                        }
                    }
                    #if os(tvOS)
                    .pickerStyle(.segmented)
                    #else
                    .pickerStyle(.menu)
                    #endif
                    .tint(theme.accent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                MHSectionHeader(title: "Quality & Filters")

                VStack(spacing: 14) {
                    HStack {
                        Text("Voorkeurskwaliteit")
                            .foregroundStyle(.white)
                        Spacer()
                        Picker("Kwaliteit", selection: $preferredQuality) {
                            ForEach(qualities, id: \.self) { q in Text(q).tag(q) }
                        }
                        .tint(theme.accent)
                    }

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

                    Divider().overlay(Color.white.opacity(0.08))

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Minimum IMDb-score")
                                .foregroundStyle(.white)
                            Spacer()
                            Text(minImdbRating == 0 ? "Uit" : String(format: "%.1f+", minImdbRating))
                                .foregroundStyle(theme.accent)
                                .font(.subheadline.weight(.semibold))
                        }
                        #if os(tvOS)
                        Picker("Minimum IMDb-score", selection: $minImdbRating) {
                            Text("Uit").tag(0.0)
                            Text("5.0+").tag(5.0)
                            Text("6.0+").tag(6.0)
                            Text("7.0+").tag(7.0)
                            Text("8.0+").tag(8.0)
                        }
                        .pickerStyle(.segmented)
                        .tint(theme.accent)
                        #else
                        Slider(value: $minImdbRating, in: 0...9, step: 0.5)
                            .tint(theme.accent)
                        #endif
                    }

                    Divider().overlay(Color.white.opacity(0.08))

                    Toggle("Verberg Anime", isOn: $hideAnime)
                        .tint(theme.accent)
                        .foregroundStyle(.white)
                }
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                MHSectionHeader(title: "Interface")

                VStack(spacing: 14) {
                    Toggle("Rotate Home banner", isOn: $rotateHomeBanner)
                        .tint(theme.accent)
                    Divider().overlay(Color.white.opacity(0.08))
                    Toggle("Play trailers on browse", isOn: $playTrailers)
                        .tint(theme.accent)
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
                            HStack(spacing: -6) {
                                Circle().fill(item.background).frame(width: 24, height: 24)
                                    .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
                                Circle().fill(item.cardBackground).frame(width: 24, height: 24)
                                    .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
                                Circle().fill(item.accent).frame(width: 24, height: 24)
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
                        .padding(16)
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

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                MHSectionHeader(title: "Startscherm rijen")

                ForEach($hubStore.homeRows) { $row in
                    Toggle(row.title, isOn: $row.isEnabled)
                        .tint(theme.accent)
                        .foregroundStyle(.white)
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

struct SwitchProfileView: View {
    @EnvironmentObject var hubStore: MediaHubStore
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @State private var showAddProfile = false
    @State private var newName = ""
    @State private var newIsKids = false
    @State private var selectedColorHex = "#2DD4BF"

    private let colorOptions = ["#2DD4BF", "#38BDF8", "#F59E0B", "#FB7185", "#A78BFA", "#34D399"]
    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                MHSectionHeader(title: "Who's watching?")

                ForEach(hubStore.profiles) { profile in
                    HStack(spacing: 14) {
                        Button {
                            hubStore.activeProfileId = profile.id
                        } label: {
                            HStack(spacing: 14) {
                                Circle()
                                    .fill(Color(hex: profile.avatarColorHex).opacity(0.25))
                                    .frame(width: 44, height: 44)
                                    .overlay(
                                        Text(String(profile.name.prefix(1)).uppercased())
                                            .font(.headline)
                                            .foregroundStyle(Color(hex: profile.avatarColorHex))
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

                // Nieuw profiel toevoegen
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
    }
}

struct ConnectedAccountsView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("traktToken") private var traktToken: String = ""
    @AppStorage("simklToken") private var simklToken: String = ""
    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                MHSectionHeader(title: "Trackers")

                VStack(alignment: .leading, spacing: 8) {
                    Text("Trakt API Token")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                    SecureField("Plak Trakt token", text: $traktToken)
                        .padding(10)
                        .background(Color.white.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                VStack(alignment: .leading, spacing: 8) {
                    Text("Simkl API Token")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                    SecureField("Plak Simkl token", text: $simklToken)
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
        .navigationTitle("Connected accounts")
    }
}

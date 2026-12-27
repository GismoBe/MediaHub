import SwiftUI

struct SettingsView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("defaultVideoPlayer") private var defaultPlayerRaw: String = VideoPlayerType.aetherEngine.rawValue
    @AppStorage("profileName") private var profileName: String = "Gismo"
    @AppStorage("preferredQuality") private var preferredQuality: String = "Best available"
    @AppStorage("subtitlesLanguage") private var subtitlesLanguage: String = "Off"

    private var theme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .mediaHub
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                // Profielkaart bovenaan
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(theme.accent.opacity(0.2))
                            .frame(width: 52, height: 52)
                        Text(String(profileName.prefix(1)).uppercased())
                            .font(.title2.bold())
                            .foregroundStyle(theme.accent)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(profileName)
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text("MediaHub · Volledig vrij")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()
                }
                .padding(16)
                .background(theme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // WATCHING
                MHSectionHeader(title: "Watching")

                NavigationLink {
                    PreferencesView()
                } label: {
                    MHCardRow(
                        icon: "slider.horizontal.3",
                        title: "Preferences",
                        value: preferredQuality,
                        theme: theme
                    )
                }
                .buttonStyle(.plain)

                NavigationLink {
                    DesignView()
                } label: {
                    MHCardRow(
                        icon: "paintpalette",
                        title: "Design",
                        value: theme.rawValue,
                        theme: theme
                    )
                }
                .buttonStyle(.plain)

                MHCardRow(
                    icon: "captions.bubble",
                    title: "Subtitles",
                    value: subtitlesLanguage,
                    showChevron: false,
                    theme: theme
                )

                // PLAYBACK
                MHSectionHeader(title: "Playback")

                NavigationLink {
                    PreferencesView()
                } label: {
                    MHCardRow(
                        icon: "play.rectangle.on.rectangle",
                        title: "Default player",
                        value: defaultPlayerRaw,
                        theme: theme
                    )
                }
                .buttonStyle(.plain)

                // SOURCES AND ACCOUNTS
                MHSectionHeader(title: "Sources and accounts")

                NavigationLink {
                    StreamingSourcesView()
                } label: {
                    MHCardRow(
                        icon: "server.rack",
                        title: "Streaming sources",
                        value: "Manage",
                        theme: theme
                    )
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

    private let qualities = ["Best available", "4K", "1080p", "720p"]
    private let languages = ["Off", "Nederlands", "English", "Français"]

    private var theme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .mediaHub
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                MHSectionHeader(title: "Play in app")

                VStack(alignment: .leading, spacing: 8) {
                    Text("Standaard videospeler")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                    Picker("Standaard videospeler", selection: $defaultPlayerRaw) {
                        ForEach(VideoPlayerType.allCases) { player in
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

                MHSectionHeader(title: "Quality & Subtitles")

                VStack(spacing: 14) {
                    HStack {
                        Text("Voorkeurskwaliteit")
                            .foregroundStyle(.white)
                        Spacer()
                        Picker("Kwaliteit", selection: $preferredQuality) {
                            ForEach(qualities, id: \.self) { q in
                                Text(q).tag(q)
                            }
                        }
                        .tint(theme.accent)
                    }

                    Divider().overlay(Color.white.opacity(0.08))

                    HStack {
                        Text("Ondertiteling")
                            .foregroundStyle(.white)
                        Spacer()
                        Picker("Ondertiteling", selection: $subtitlesLanguage) {
                            ForEach(languages, id: \.self) { lang in
                                Text(lang).tag(lang)
                            }
                        }
                        .tint(theme.accent)
                    }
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

    private var currentTheme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .mediaHub
    }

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
                                Circle()
                                    .fill(item.background)
                                    .frame(width: 24, height: 24)
                                    .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
                                Circle()
                                    .fill(item.cardBackground)
                                    .frame(width: 24, height: 24)
                                    .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
                                Circle()
                                    .fill(item.accent)
                                    .frame(width: 24, height: 24)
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
                                .stroke(
                                    appThemeRaw == item.rawValue ? currentTheme.accent : Color.clear,
                                    lineWidth: 1.5
                                )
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

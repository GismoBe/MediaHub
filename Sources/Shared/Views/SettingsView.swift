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

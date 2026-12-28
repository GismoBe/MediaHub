import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var hubStore: MediaHubStore
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("defaultVideoPlayer") private var defaultPlayerRaw: String = VideoPlayerType.aetherEngine.rawValue
    @AppStorage("preferredQuality") private var preferredQuality: String = "Best available"
    @AppStorage("subtitlesLanguage") private var subtitlesLanguage: String = "Off"
    @AppStorage("profilePinEnabled") private var profilePinEnabled: Bool = false

    @AppStorage("hideAnime") private var hideAnime: Bool = false
    @AppStorage("hideIndianCinema") private var hideIndianCinema: Bool = false
    @AppStorage("hideTalkNewsReality") private var hideTalkNewsReality: Bool = false
    @AppStorage("minImdbRating") private var minImdbRating: Double = 0.0
    @AppStorage("hiddenLanguages") private var hiddenLanguagesRaw: String = ""
    @AppStorage("traktToken") private var traktToken: String = ""
    @AppStorage("simklToken") private var simklToken: String = ""
    @AppStorage("torBoxApiKey") private var torBoxKey: String = ""
    @AppStorage("realDebridApiKey") private var realDebridKey: String = ""

    private let bgColor = Color(hex: "#0B1017")
    private var theme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .mediaHub
    }

    private var activeFilterCount: Int {
        var count = 0
        if hideAnime { count += 1 }
        if hideIndianCinema { count += 1 }
        if hideTalkNewsReality { count += 1 }
        if minImdbRating > 0 { count += 1 }
        if !hiddenLanguagesRaw.isEmpty { count += 1 }
        return count
    }

    private var sourcesSummary: String {
        if !torBoxKey.isEmpty { return "TorBox active" }
        if !realDebridKey.isEmpty { return "Real-Debrid" }
        return "Debrid & Addons"
    }

    private var accountsSummary: String {
        let connected = [!traktToken.isEmpty, !simklToken.isEmpty].filter { $0 }.count
        return connected == 0 ? "Not connected" : "\(connected) connected"
    }

    private var gridColumns: [GridItem] {
        #if os(tvOS)
        [GridItem(.flexible(), spacing: 20), GridItem(.flexible(), spacing: 20)]
        #else
        [GridItem(.flexible())]
        #endif
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                #if os(tvOS)
                Text("SETTINGS")
                    .font(.title2.weight(.heavy))
                    .tracking(1.0)
                    .foregroundStyle(.white)
                    .padding(.bottom, 4)
                #endif

                AuroraProfileCardLink(hubStore: hubStore, theme: theme)

                VStack(alignment: .leading, spacing: 14) {
                    sectionHeader("WATCHING")

                    LazyVGrid(columns: gridColumns, spacing: 18) {
                        AuroraSettingsCardLink(
                            icon: "slider.horizontal.3",
                            title: "Preferences",
                            value: activeFilterCount == 0 ? preferredQuality : "\(activeFilterCount) filters on",
                            theme: theme
                        ) { PreferencesView() }

                        AuroraSettingsCardLink(
                            icon: "paintpalette",
                            title: "Design",
                            value: theme.rawValue,
                            theme: theme
                        ) { DesignView() }

                        AuroraSettingsCardLink(
                            icon: "list.bullet.rectangle",
                            title: "Home rows",
                            value: "\(hubStore.homeRows.filter { $0.isEnabled }.count) active",
                            theme: theme
                        ) { HomeRowsView() }

                        AuroraSettingsCardLink(
                            icon: "captions.bubble",
                            title: "Subtitles",
                            value: subtitlesLanguage,
                            theme: theme
                        ) { SubtitlesSettingsView() }

                        AuroraSettingsCardLink(
                            icon: "arrow.down.circle",
                            title: "Downloads",
                            value: "Offline",
                            theme: theme
                        ) { DownloadsView() }

                        AuroraSettingsCardLink(
                            icon: "person.2",
                            title: "Switch profile",
                            value: hubStore.activeProfile.name,
                            theme: theme
                        ) { SwitchProfileView() }

                        AuroraSettingsCardLink(
                            icon: "lock.shield",
                            title: "Profile protection",
                            value: profilePinEnabled ? "Aan" : "Uit",
                            theme: theme
                        ) { ProfileProtectionView() }

                        AuroraSettingsCardLink(
                            icon: "play.rectangle.on.rectangle",
                            title: "Videospeler",
                            value: defaultPlayerRaw == VideoPlayerType.aetherEngine.rawValue
                                ? "AetherEngine"
                                : defaultPlayerRaw,
                            theme: theme
                        ) { ExternalPlayerView() }
                    }
                }

                VStack(alignment: .leading, spacing: 14) {
                    sectionHeader("SOURCES AND ACCOUNTS")

                    LazyVGrid(columns: gridColumns, spacing: 18) {
                        AuroraSettingsCardLink(
                            icon: "server.rack",
                            title: "Streaming sources",
                            value: sourcesSummary,
                            theme: theme
                        ) { StreamingSourcesView() }

                        AuroraSettingsCardLink(
                            icon: "link",
                            title: "Connected accounts",
                            value: accountsSummary,
                            theme: theme
                        ) { ConnectedAccountsView() }

                        AuroraSettingsCardLink(
                            icon: "rectangle.connected.to.line.below",
                            title: "Link devices",
                            value: "Sync",
                            theme: theme
                        ) { LinkDevicesView() }
                    }
                }
            }
            .padding(tvOSPadding)
        }
        .background(bgColor.ignoresSafeArea())
        #if !os(tvOS)
        .navigationTitle("Settings")
        #endif
    }

    private var tvOSPadding: CGFloat {
        #if os(tvOS)
        40
        #else
        16
        #endif
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.heavy))
            .tracking(1.0)
            .foregroundStyle(.white.opacity(0.6))
    }
}

private struct AuroraProfileCardLink: View {
    @ObservedObject var hubStore: MediaHubStore
    let theme: AppTheme
    @FocusState private var isFocused: Bool

    var body: some View {
        NavigationLink {
            SwitchProfileView()
        } label: {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(Color(hex: hubStore.activeProfile.avatarColorHex))
                        .frame(width: 58, height: 58)
                    Text(ProfileAvatarStore.emoji(for: hubStore.activeProfile.id, fallbackName: hubStore.activeProfile.name))
                        .font(.title2)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(hubStore.activeProfile.name)
                        .font(.headline.bold())
                        .foregroundStyle(.white)
                    Text(hubStore.activeProfile.isKids ? "Kids Profile" : "MediaHub · Full Access")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }

                Spacer()
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isFocused ? .white : .white.opacity(0.4))
            }
            .padding(18)
            .background(Color.white.opacity(isFocused ? 0.14 : 0.06))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isFocused ? Color.white : Color.white.opacity(0.08), lineWidth: isFocused ? 3 : 1)
            )
            .scaleEffect(isFocused ? 1.02 : 1.0)
            .animation(.easeOut(duration: 0.15), value: isFocused)
        }
        .buttonStyle(.plain)
        .focused($isFocused)
    }
}

private struct AuroraSettingsCardLink<Destination: View>: View {
    let icon: String
    let title: String
    let value: String
    let theme: AppTheme
    @ViewBuilder let destination: () -> Destination
    @FocusState private var isFocused: Bool

    var body: some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(isFocused ? theme.accent : .white.opacity(0.8))
                    .frame(width: 34)

                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Spacer()

                Text(value)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isFocused ? .white : .white.opacity(0.35))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 20)
            .background(Color.white.opacity(isFocused ? 0.14 : 0.06))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isFocused ? Color.white : Color.white.opacity(0.08), lineWidth: isFocused ? 3 : 1)
            )
            .scaleEffect(isFocused ? 1.03 : 1.0)
            .animation(.easeOut(duration: 0.15), value: isFocused)
        }
        .buttonStyle(.plain)
        .focused($isFocused)
    }
}

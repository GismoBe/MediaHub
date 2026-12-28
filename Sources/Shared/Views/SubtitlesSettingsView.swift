import SwiftUI

struct SubtitlesSettingsView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("useOpenSubtitlesAddon") private var subtitlesEnabled: Bool = true
    @AppStorage("subtitlesLanguage") private var selectedLanguage: String = "English"
    @AppStorage("subtitleSize") private var selectedSize: String = "Normal"
    @AppStorage("subtitleColor") private var selectedColor: String = "White"
    @AppStorage("subtitleOutline") private var selectedOutline: String = "Thin"
    @AppStorage("subtitleBackground") private var selectedBackground: String = "None"
    @AppStorage("subtitlePosition") private var selectedPosition: String = "Normal"
    @AppStorage("openSubtitlesUsername") private var openSubUsername: String = ""
    @AppStorage("openSubtitlesPassword") private var openSubPassword: String = ""

    @State private var showSavedToast = false

    private var theme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .mediaHub }

    private let languages = [
        "English", "Spanish", "French", "German", "Italian",
        "Portuguese", "Portuguese (Brazil)", "Dutch", "Polish",
        "Swedish", "Turkish", "Russian", "Arabic", "Hindi",
        "Japanese", "Korean", "Chinese (Simplified)"
    ]

    private let sizes = ["Small", "Medium small", "Normal", "Large", "Larger", "Huge"]
    private let colors = ["White", "Yellow", "Cyan", "Green"]
    private let outlines = ["None", "Thin", "Medium", "Thick", "Heavy"]
    private let backgrounds = ["None", "25%", "50%", "75%", "Solid"]
    private let positions = ["Bottom", "Normal", "Higher", "Highest"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Intro & Toggle
                VStack(alignment: .leading, spacing: 12) {
                    Text("When on, subtitles for what you play are fetched from OpenSubtitles and shown over the video.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Toggle(isOn: $subtitlesEnabled) {
                        Text("Subtitles")
                            .font(.headline)
                            .foregroundStyle(.white)
                    }
                    .tint(theme.accent)
                    .padding(16)
                    .background(theme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                if subtitlesEnabled {
                    // LANGUAGE
                    VStack(alignment: .leading, spacing: 12) {
                        sectionHeader("LANGUAGE")
                        FlowChipGrid(
                            items: languages,
                            selection: $selectedLanguage,
                            theme: theme
                        )
                    }

                    // SUBTITLE STYLE + Live Preview
                    VStack(alignment: .leading, spacing: 12) {
                        sectionHeader("SUBTITLE STYLE")

                        ZStack {
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color(hex: "#101820"))
                                .frame(height: 110)

                            Text("This is how your subtitles will look.")
                                .font(.system(size: previewFontSize, weight: .semibold))
                                .foregroundStyle(previewColor)
                                .shadow(color: .black.opacity(previewOutlineOpacity), radius: previewOutlineRadius)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.black.opacity(previewBackgroundOpacity))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .padding(.horizontal, 16)
                        }

                        Text("How the subtitles MediaHub shows look on this profile. Subtitles built into a video file are drawn by the player, so these settings do not change those.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    // Size
                    optionCard(title: "Size", items: sizes, selection: $selectedSize)

                    // Colour
                    optionCard(title: "Colour", items: colors, selection: $selectedColor)

                    // Outline
                    optionCard(title: "Outline", items: outlines, selection: $selectedOutline)

                    // Background
                    optionCard(title: "Background", items: backgrounds, selection: $selectedBackground)

                    // Position
                    optionCard(title: "Position", items: positions, selection: $selectedPosition)

                    // OPENSUBTITLES ACCOUNT
                    VStack(alignment: .leading, spacing: 12) {
                        sectionHeader("OPENSUBTITLES ACCOUNT")

                        Text("Optional. An account raises the daily download limit.")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        VStack(spacing: 12) {
                            TextField("Username", text: $openSubUsername)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding(14)
                                .background(theme.cardBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                                .foregroundStyle(.white)

                            SecureField("Password", text: $openSubPassword)
                                .padding(14)
                                .background(theme.cardBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                                .foregroundStyle(.white)

                            Button {
                                showSavedToast = true
                            } label: {
                                Text(showSavedToast ? "Saved" : "Sign in")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(theme.cardBackground)
                                    .foregroundStyle(.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding()
            .padding(.bottom, 32)
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Subtitles")
        #if !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .tracking(0.8)
    }

    private func optionCard(title: String, items: [String], selection: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(items, id: \.self) { item in
                        let isSelected = selection.wrappedValue == item
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                selection.wrappedValue = item
                            }
                        } label: {
                            Text(item)
                                .font(.subheadline.weight(isSelected ? .bold : .medium))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(isSelected ? theme.accent : Color.white.opacity(0.08))
                                .foregroundStyle(isSelected ? .black : .white)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(10)
            }
            .background(theme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    // MARK: - Live Preview Helpers
    private var previewFontSize: CGFloat {
        switch selectedSize {
        case "Small": return 14
        case "Medium small": return 16
        case "Large": return 22
        case "Larger": return 25
        case "Huge": return 28
        default: return 19
        }
    }

    private var previewColor: Color {
        switch selectedColor {
        case "Yellow": return .yellow
        case "Cyan": return .cyan
        case "Green": return .green
        default: return .white
        }
    }

    private var previewOutlineRadius: CGFloat {
        switch selectedOutline {
        case "None": return 0
        case "Thin": return 1.5
        case "Medium": return 3
        case "Thick": return 5
        case "Heavy": return 7
        default: return 1.5
        }
    }

    private var previewOutlineOpacity: Double {
        selectedOutline == "None" ? 0 : 0.95
    }

    private var previewBackgroundOpacity: Double {
        switch selectedBackground {
        case "25%": return 0.25
        case "50%": return 0.50
        case "75%": return 0.75
        case "Solid": return 1.0
        default: return 0.0
        }
    }
}

/// Flow-grid voor de taal-chips
private struct FlowChipGrid: View {
    let items: [String]
    @Binding var selection: String
    let theme: AppTheme

    var body: some View {
        let columns = [GridItem(.adaptive(minimum: 95), spacing: 8)]
        LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { item in
                let isSelected = selection == item
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selection = item
                    }
                } label: {
                    Text(item)
                        .font(.subheadline.weight(isSelected ? .bold : .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(isSelected ? theme.accent : theme.cardBackground)
                        .foregroundStyle(isSelected ? .black : .white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

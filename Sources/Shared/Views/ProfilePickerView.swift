import SwiftUI

enum ProfileAvatarStore {
    static let availableEmojis = [
        "🦊", "🐺", "🐻", "🐼", "🦁", "🐯",
        "🐸", "🦉", "🐧", "🦄", "🐙", "🦖",
        "😎", "🤠", "🤖", "👻", "🔥", "🎮",
        "🐶", "🐱", "🐰", "🐨", "🦕", "🚀"
    ]

    static func emoji(for profileId: String, fallbackName: String) -> String {
        let key = "profileEmoji_\(profileId)"
        if let saved = UserDefaults.standard.string(forKey: key), !saved.isEmpty {
            return saved
        }
        return String(fallbackName.prefix(1)).uppercased()
    }

    static func setEmoji(_ emoji: String, for profileId: String) {
        let key = "profileEmoji_\(profileId)"
        UserDefaults.standard.set(emoji, forKey: key)
    }
}

struct ProfilePickerView: View {
    @EnvironmentObject var hubStore: MediaHubStore
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue
    @AppStorage("autoSelectDefaultProfile") private var autoSelectDefault: Bool = false
    @AppStorage("defaultProfileId") private var defaultProfileId: String = ""
    @AppStorage("showWelcomeScreen") private var showWelcomeScreen: Bool = true

    let onProfileSelected: () -> Void

    @State private var isEditing = false
    @State private var showAddSheet = false
    @State private var editingProfileID: String?
    @FocusState private var focusedProfileID: String?
    @FocusState private var isEditButtonFocused: Bool
    @FocusState private var isAutoToggleFocused: Bool

    @State private var welcomeName: String?
    @State private var welcomeEmoji: String = "🦊"
    @State private var welcomeColorHex: String = "#C2410C"

    private let bgColor = Color(hex: "#0B1017")
    private var theme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .mediaHub
    }

    private var avatarSize: CGFloat {
        #if os(tvOS)
        130
        #else
        96
        #endif
    }

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 100), spacing: 24)]
    }

    var body: some View {
        ZStack {
            MHBackground()

            if let name = welcomeName {
                VStack(spacing: 20) {
                    Circle()
                        .fill(Color(hex: welcomeColorHex))
                        .frame(width: 140, height: 140)
                        .overlay(Text(welcomeEmoji).font(.system(size: 68)))
                        .shadow(color: Color(hex: welcomeColorHex).opacity(0.45), radius: 24)

                    Text("Welcome back, \(name)")
                        .font(.title.bold())
                        .foregroundStyle(.white)
                }
                .transition(.scale.combined(with: .opacity))
            } else {
                VStack(spacing: 32) {
                    Spacer()

                    VStack(spacing: 12) {
                        MHBundleImage(name: "mh_logo_header")
                            .scaledToFit()
                            .contrast(1.25)
                            .blendMode(.screen)
                            .frame(height: 80)

                        Text(tr(isEditing ? "Edit profiles" : "Who's watching?"))
                            .font(.title.weight(.heavy))
                            .foregroundStyle(.white)
                    }

                    #if os(tvOS)
                    HStack(spacing: 48) {
                        profileButtons
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
                    #else
                    LazyVGrid(columns: gridColumns, spacing: 24) {
                        profileButtons
                    }
                    .padding(.horizontal, 28)
                    #endif

                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isEditing.toggle()
                        }
                    } label: {
                        Text(tr(isEditing ? "Done" : "Edit profiles"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 12)
                            .background(Color.white.opacity(isEditButtonFocused ? 0.24 : 0.12))
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(isEditButtonFocused ? Color.white : Color.clear, lineWidth: 2.5)
                            )
                            .scaleEffect(isEditButtonFocused ? 1.05 : 1.0)
                            .animation(.easeOut(duration: 0.14), value: isEditButtonFocused)
                    }
                    .buttonStyle(MHFlatButtonStyle())
                    .mhDisableNativeFocusEffect()
                    .focused($isEditButtonFocused)
                    .padding(.top, 8)

                    Spacer()

                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            autoSelectDefault.toggle()
                        }
                    } label: {
                        HStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tr("Automatisch standaard profiel"))
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.white)
                                Text(tr("Sla dit scherm over bij het openen van de app."))
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.6))
                            }

                            Spacer()

                            ZStack(alignment: autoSelectDefault ? .trailing : .leading) {
                                Capsule()
                                    .fill(autoSelectDefault ? theme.accent : Color.white.opacity(0.2))
                                    .frame(width: 56, height: 32)
                                Circle()
                                    .fill(autoSelectDefault ? Color.black : Color.white)
                                    .frame(width: 24, height: 24)
                                    .padding(4)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 14)
                        .background(Color.white.opacity(isAutoToggleFocused ? 0.14 : 0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(isAutoToggleFocused ? Color.white : Color.white.opacity(0.08), lineWidth: isAutoToggleFocused ? 2.5 : 1)
                        )
                        .scaleEffect(isAutoToggleFocused ? 1.02 : 1.0)
                        .animation(.easeOut(duration: 0.14), value: isAutoToggleFocused)
                    }
                    .buttonStyle(MHFlatButtonStyle())
                    .mhDisableNativeFocusEffect()
                    .focused($isAutoToggleFocused)
                    .frame(maxWidth: 620)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 28)
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddProfileSheet(theme: theme)
                .environmentObject(hubStore)
        }
        .sheet(item: Binding(
            get: { editingProfileID.map { IdentifiableProfileID(id: $0) } },
            set: { editingProfileID = $0?.id }
        )) { wrapper in
            EditProfileEmojiSheet(
                profileId: wrapper.id,
                theme: theme,
                defaultProfileId: $defaultProfileId,
                autoSelectDefault: $autoSelectDefault
            )
            .environmentObject(hubStore)
        }
    }

    @ViewBuilder
    private var profileButtons: some View {
        ForEach(hubStore.profiles) { profile in
            let isFocused = (focusedProfileID == profile.id)
            Button {
                if isEditing {
                    editingProfileID = profile.id
                } else if showWelcomeScreen {
                    welcomeEmoji = ProfileAvatarStore.emoji(for: profile.id, fallbackName: profile.name)
                    welcomeColorHex = profile.avatarColorHex
                    withAnimation(.easeOut(duration: 0.25)) {
                        welcomeName = profile.name
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                        hubStore.activeProfileId = profile.id
                        onProfileSelected()
                    }
                } else {
                    hubStore.activeProfileId = profile.id
                    onProfileSelected()
                }
            } label: {
                VStack(spacing: 14) {
                    ZStack(alignment: .topTrailing) {
                        Circle()
                            .fill(Color(hex: profile.avatarColorHex))
                            .frame(width: avatarSize, height: avatarSize)
                            .overlay(
                                Text(ProfileAvatarStore.emoji(for: profile.id, fallbackName: profile.name))
                                    .font(.system(size: avatarSize * 0.46))
                            )
                            .overlay(
                                Circle()
                                    .stroke(isFocused ? Color.white : Color.clear, lineWidth: 5)
                            )
                            .shadow(color: isFocused ? Color.white.opacity(0.4) : .clear, radius: 14)

                        if isEditing {
                            Circle()
                                .fill(Color.black.opacity(0.75))
                                .frame(width: 32, height: 32)
                                .overlay(
                                    Image(systemName: "pencil")
                                        .font(.caption.bold())
                                        .foregroundStyle(.white)
                                )
                                .offset(x: 4, y: -4)
                        } else if defaultProfileId == profile.id && autoSelectDefault {
                            Circle()
                                .fill(theme.accent)
                                .frame(width: 26, height: 26)
                                .overlay(
                                    Image(systemName: "checkmark")
                                        .font(.caption2.bold())
                                        .foregroundStyle(.black)
                                )
                                .offset(x: 2, y: -2)
                        }
                    }

                    Text(profile.name)
                        .font(.headline.weight(isFocused ? .bold : .medium))
                        .foregroundStyle(isFocused ? .white : .white.opacity(0.8))
                        .lineLimit(1)
                }
                .scaleEffect(isFocused ? 1.12 : 1.0)
                .animation(.easeOut(duration: 0.16), value: isFocused)
            }
            .buttonStyle(MHFlatButtonStyle())
            .mhDisableNativeFocusEffect()
            .focused($focusedProfileID, equals: profile.id)
        }

        let addFocused = (focusedProfileID == "__add__")
        Button {
            showAddSheet = true
        } label: {
            VStack(spacing: 14) {
                Circle()
                    .stroke(style: StrokeStyle(lineWidth: addFocused ? 3 : 2, dash: [6, 6]))
                    .foregroundStyle(addFocused ? .white : .white.opacity(0.4))
                    .frame(width: avatarSize, height: avatarSize)
                    .overlay(
                        Image(systemName: "plus")
                            .font(.system(size: 36, weight: .light))
                            .foregroundStyle(addFocused ? .white : .white.opacity(0.75))
                    )

                Text(tr("Add"))
                    .font(.headline.weight(addFocused ? .bold : .medium))
                    .foregroundStyle(addFocused ? .white : .white.opacity(0.8))
            }
            .scaleEffect(addFocused ? 1.12 : 1.0)
            .animation(.easeOut(duration: 0.16), value: addFocused)
        }
        .buttonStyle(MHFlatButtonStyle())
        .mhDisableNativeFocusEffect()
        .focused($focusedProfileID, equals: "__add__")
    }
}

private struct IdentifiableProfileID: Identifiable {
    let id: String
}

private struct MHEmojiOptionButton: View {
    let emoji: String
    let isSelected: Bool
    let accent: Color
    let action: () -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        Button(action: action) {
            Text(emoji)
                .font(.title2)
                .frame(width: 52, height: 52)
                .background(isSelected ? accent.opacity(0.3) : Color.white.opacity(isFocused ? 0.18 : 0.06))
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(isFocused ? Color.white : (isSelected ? accent : Color.clear), lineWidth: isFocused ? 2.5 : 2)
                )
                .scaleEffect(isFocused ? 1.1 : 1.0)
                .animation(.easeOut(duration: 0.14), value: isFocused)
        }
        .buttonStyle(MHFlatButtonStyle())
        .mhDisableNativeFocusEffect()
        .focused($isFocused)
    }
}

private struct AddProfileSheet: View {
    @EnvironmentObject var hubStore: MediaHubStore
    @Environment(\.dismiss) var dismiss
    let theme: AppTheme

    @State private var name = ""
    @State private var selectedEmoji = "🦊"
    @State private var selectedColorHex = "#C2410C"
    @State private var isKids = false
    @FocusState private var isKidsFocused: Bool

    private let colorOptions = ["#C2410C", "#2DD4BF", "#38BDF8", "#F59E0B", "#FB7185", "#A78BFA", "#34D399"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Circle()
                        .fill(Color(hex: selectedColorHex))
                        .frame(width: 96, height: 96)
                        .overlay(Text(selectedEmoji).font(.system(size: 48)))
                        .padding(.top, 8)

                    TextField(tr("Naam"), text: $name)
                        .padding(12)
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .foregroundStyle(.white)

                    VStack(alignment: .leading, spacing: 10) {
                        Text(tr("Kies een icoontje"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 12)], spacing: 12) {
                            ForEach(ProfileAvatarStore.availableEmojis, id: \.self) { emoji in
                                MHEmojiOptionButton(
                                    emoji: emoji,
                                    isSelected: selectedEmoji == emoji,
                                    accent: theme.accent
                                ) {
                                    selectedEmoji = emoji
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text(tr("Achtergrondkleur"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                        HStack(spacing: 12) {
                            ForEach(colorOptions, id: \.self) { hex in
                                Button {
                                    selectedColorHex = hex
                                } label: {
                                    Circle()
                                        .fill(Color(hex: hex))
                                        .frame(width: 36, height: 36)
                                        .overlay(
                                            Circle().stroke(Color.white, lineWidth: selectedColorHex == hex ? 2.5 : 0)
                                        )
                                }
                                .buttonStyle(MHFlatButtonStyle())
                                .mhDisableNativeFocusEffect()
                            }
                        }
                    }

                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            isKids.toggle()
                        }
                    } label: {
                        HStack {
                            Text(tr("Kids profiel"))
                                .font(.body.weight(.medium))
                                .foregroundStyle(.white)
                            Spacer()
                            ZStack(alignment: isKids ? .trailing : .leading) {
                                Capsule()
                                    .fill(isKids ? theme.accent : Color.white.opacity(0.2))
                                    .frame(width: 56, height: 32)
                                Circle()
                                    .fill(isKids ? Color.black : Color.white)
                                    .frame(width: 24, height: 24)
                                    .padding(4)
                            }
                        }
                        .padding(14)
                        .background(Color.white.opacity(isKidsFocused ? 0.14 : 0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(isKidsFocused ? Color.white : Color.clear, lineWidth: 2)
                        )
                    }
                    .buttonStyle(MHFlatButtonStyle())
                    .mhDisableNativeFocusEffect()
                    .focused($isKidsFocused)
                }
                .padding()
            }
            .background(Color(hex: "#0B1017").ignoresSafeArea())
            .navigationTitle(tr("Nieuw profiel"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Annuleer")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Opslaan")) {
                        let trimmed = name.trimmingCharacters(in: .whitespaces)
                        guard !trimmed.isEmpty else { return }
                        let beforeIDs = Set(hubStore.profiles.map { $0.id })
                        hubStore.addProfile(name: trimmed, colorHex: selectedColorHex, isKids: isKids)
                        if let created = hubStore.profiles.first(where: { !beforeIDs.contains($0.id) }) {
                            ProfileAvatarStore.setEmoji(selectedEmoji, for: created.id)
                        }
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

private struct MHRingStyle: ButtonStyle {
    let selected: Bool
    func makeBody(configuration: Configuration) -> some View { Ring(configuration: configuration, selected: selected) }

    private struct Ring: View {
        let configuration: Configuration
        let selected: Bool
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .padding(5)
                .overlay(Capsule().stroke(Color.white.opacity(isFocused ? 1 : (selected ? 0.55 : 0)), lineWidth: isFocused ? 4 : 2))
                .scaleEffect(isFocused ? 1.12 : 1)
                .animation(.easeOut(duration: 0.15), value: isFocused)
        }
    }
}

private struct EditProfileEmojiSheet: View {
    @EnvironmentObject var hubStore: MediaHubStore
    @Environment(\.dismiss) var dismiss
    let profileId: String
    let theme: AppTheme
    @Binding var defaultProfileId: String
    @Binding var autoSelectDefault: Bool

    @State private var selectedEmoji = "🦊"
    @State private var name = ""
    @State private var colorHex = "#E8683C"

    private let colors = ["#E8683C", "#E5484D", "#F5A524", "#30A46C", "#12A5B5", "#2F7CF6", "#6E56CF", "#D6409F", "#64748B"]

    #if os(tvOS)
    private let tile: CGFloat = 76
    private let preview: CGFloat = 260
    #else
    private let tile: CGFloat = 46
    private let preview: CGFloat = 110
    #endif

    private var profile: UserProfile? { hubStore.profiles.first { $0.id == profileId } }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(tr(title).uppercased()).font(.caption2.weight(.heavy)).tracking(1.5).opacity(0.6)
            content()
        }
    }

    private var card: some View {
        VStack(spacing: 22) {
            Circle()
                .fill(Color(hex: colorHex))
                .frame(width: preview, height: preview)
                .overlay(Text(selectedEmoji).font(.system(size: preview * 0.5)))
                .shadow(color: Color(hex: colorHex).opacity(0.7), radius: 40)
            Text(name).font(.title3.bold()).lineLimit(1)
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 34) {
            section("Name") { TextField(tr("Name"), text: $name) }
            section("Picture") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: tile + 10), spacing: 14)], alignment: .leading, spacing: 14) {
                    ForEach(ProfileAvatarStore.availableEmojis, id: \.self) { emoji in
                        Button { selectedEmoji = emoji } label: {
                            Text(emoji).font(.system(size: tile * 0.5))
                                .frame(width: tile, height: tile)
                                .background(Color.white.opacity(0.14), in: Circle())
                        }
                        .buttonStyle(MHRingStyle(selected: selectedEmoji == emoji))
                    }
                }
            }
            section("Background") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: tile), spacing: 10)], alignment: .leading, spacing: 10) {
                    ForEach(colors, id: \.self) { hex in
                        Button { colorHex = hex } label: {
                            Circle().fill(Color(hex: hex)).frame(width: tile * 0.7, height: tile * 0.7)
                        }
                        .buttonStyle(MHRingStyle(selected: colorHex == hex))
                    }
                }
            }
            HStack(spacing: 20) {
                Button { save() } label: { Label(tr("Save"), systemImage: "checkmark") }
                Button(tr("Annuleer")) { dismiss() }
                Button {
                    defaultProfileId = profileId
                    autoSelectDefault = true
                } label: {
                    Label(tr(defaultProfileId == profileId ? "Standaard profiel" : "Als standaard"),
                          systemImage: defaultProfileId == profileId ? "star.fill" : "star")
                }
                if hubStore.profiles.count > 1, let profile {
                    Button(role: .destructive) {
                        hubStore.deleteProfile(profile)
                        dismiss()
                    } label: { Image(systemName: "trash") }
                }
            }
        }
    }

    private func save() {
        if let i = hubStore.profiles.firstIndex(where: { $0.id == profileId }) {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { hubStore.profiles[i].name = trimmed }
            hubStore.profiles[i].avatarColorHex = colorHex
        }
        ProfileAvatarStore.setEmoji(selectedEmoji, for: profileId)
        dismiss()
    }

    var body: some View {
        ScrollView {
            #if os(tvOS)
            HStack(alignment: .top, spacing: 90) {
                card.frame(width: 420).padding(.top, 80)
                form.frame(maxWidth: 1000)
            }
            .padding(60)
            #else
            VStack(spacing: 28) { card; form }.padding()
            #endif
        }
        .foregroundStyle(.white)
        .background(LinearGradient(colors: [Color(hex: colorHex).opacity(0.35), Color(hex: "#0B1017")],
                                   startPoint: .topLeading, endPoint: .center)
            .background(Color(hex: "#0B1017")).ignoresSafeArea())
        .onAppear {
            if let profile {
                name = profile.name
                colorHex = profile.avatarColorHex
                selectedEmoji = ProfileAvatarStore.emoji(for: profile.id, fallbackName: profile.name)
            }
        }
    }
}

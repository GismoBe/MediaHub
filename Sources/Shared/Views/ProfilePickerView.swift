import SwiftUI

/// Opslag voor profiel-emoji's zonder dat MediaHubStore aangepast hoeft te worden.
enum ProfileAvatarStore {
    static let availableEmojis = [
        "🦊", "🐺", "🐻", "🐼", "🦁", "🐯",
        "🐸", "🦉", "🐧", "🦄", "🐙", "🦖",
        "😎", "🤠", "🤖", "👻", "🔥", "🎮"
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

    // Welcome back tussenscherm
    @State private var welcomeName: String?
    @State private var welcomeEmoji: String = "🦊"
    @State private var welcomeColorHex: String = "#C2410C"

    private var theme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .mediaHub
    }

    private var avatarSize: CGFloat {
        #if os(tvOS)
        120
        #else
        96
        #endif
    }

    private var gridColumns: [GridItem] {
        #if os(tvOS)
        [GridItem(.adaptive(minimum: 150), spacing: 36)]
        #else
        [GridItem(.adaptive(minimum: 100), spacing: 24)]
        #endif
    }

    var body: some View {
        ZStack {
            Color(hex: "#0A0F14").ignoresSafeArea()

            if let name = welcomeName {
                // Welcome back animatie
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
                VStack(spacing: 28) {
                    Spacer()

                    Text("MediaHub")
                        .font(.system(size: 38, weight: .bold))
                        .foregroundStyle(.white)

                    Text(isEditing ? "Edit profiles" : "Who's watching?")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.95))

                    LazyVGrid(columns: gridColumns, spacing: 28) {
                        ForEach(hubStore.profiles) { profile in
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
                                VStack(spacing: 12) {
                                    ZStack(alignment: .topTrailing) {
                                        Circle()
                                            .fill(Color(hex: profile.avatarColorHex))
                                            .frame(width: avatarSize, height: avatarSize)
                                            .overlay(
                                                Text(ProfileAvatarStore.emoji(for: profile.id, fallbackName: profile.name))
                                                    .font(.system(size: avatarSize * 0.48))
                                            )

                                        if isEditing {
                                            Circle()
                                                .fill(Color.black.opacity(0.75))
                                                .frame(width: 30, height: 30)
                                                .overlay(
                                                    Image(systemName: "pencil")
                                                        .font(.caption.bold())
                                                        .foregroundStyle(.white)
                                                )
                                                .offset(x: 4, y: -4)
                                        } else if defaultProfileId == profile.id && autoSelectDefault {
                                            Circle()
                                                .fill(theme.accent)
                                                .frame(width: 24, height: 24)
                                                .overlay(
                                                    Image(systemName: "checkmark")
                                                        .font(.caption2.bold())
                                                        .foregroundStyle(.black)
                                                )
                                                .offset(x: 2, y: -2)
                                        }
                                    }

                                    Text(profile.name)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                }
                                .padding(8)
                            }
                            #if os(tvOS)
                            .buttonStyle(.card)
                            #else
                            .buttonStyle(.plain)
                            #endif
                        }

                        Button {
                            showAddSheet = true
                        } label: {
                            VStack(spacing: 12) {
                                Circle()
                                    .stroke(style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
                                    .foregroundStyle(.white.opacity(0.35))
                                    .frame(width: avatarSize, height: avatarSize)
                                    .overlay(
                                        Image(systemName: "plus")
                                            .font(.system(size: 32, weight: .light))
                                            .foregroundStyle(.white.opacity(0.7))
                                    )

                                Text("Add")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.white.opacity(0.8))
                            }
                            .padding(8)
                        }
                        #if os(tvOS)
                        .buttonStyle(.card)
                        #else
                        .buttonStyle(.plain)
                        #endif
                    }
                    .padding(.horizontal, 28)

                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isEditing.toggle()
                        }
                    } label: {
                        Text(isEditing ? "Done" : "Edit profiles")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 12)
                            .background(Color.white.opacity(0.1))
                            .clipShape(Capsule())
                    }
                    #if os(tvOS)
                    .buttonStyle(.card)
                    #else
                    .buttonStyle(.plain)
                    #endif
                    .padding(.top, 8)

                    Spacer()

                    Toggle(isOn: $autoSelectDefault) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Automatisch standaard profiel")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.white)
                            Text("Sla dit scherm over bij het openen van de app.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(theme.accent)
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
}

private struct IdentifiableProfileID: Identifiable {
    let id: String
}

private struct AddProfileSheet: View {
    @EnvironmentObject var hubStore: MediaHubStore
    @Environment(\.dismiss) var dismiss
    let theme: AppTheme

    @State private var name = ""
    @State private var selectedEmoji = "🦊"
    @State private var selectedColorHex = "#C2410C"
    @State private var isKids = false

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

                    TextField("Naam", text: $name)
                        .padding(12)
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .foregroundStyle(.white)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Kies een icoontje")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 12)], spacing: 12) {
                            ForEach(ProfileAvatarStore.availableEmojis, id: \.self) { emoji in
                                Button {
                                    selectedEmoji = emoji
                                } label: {
                                    Text(emoji)
                                        .font(.title2)
                                        .frame(width: 52, height: 52)
                                        .background(selectedEmoji == emoji ? theme.accent.opacity(0.3) : Color.white.opacity(0.06))
                                        .clipShape(Circle())
                                        .overlay(
                                            Circle().stroke(selectedEmoji == emoji ? theme.accent : Color.clear, lineWidth: 2)
                                        )
                                }
                                #if os(tvOS)
                                .buttonStyle(.card)
                                #else
                                .buttonStyle(.plain)
                                #endif
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Achtergrondkleur")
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
                                #if os(tvOS)
                                .buttonStyle(.card)
                                #else
                                .buttonStyle(.plain)
                                #endif
                            }
                        }
                    }

                    Toggle("Kids profiel", isOn: $isKids)
                        .tint(theme.accent)
                        .foregroundStyle(.white)
                }
                .padding()
            }
            .background(Color(hex: "#0A0F14").ignoresSafeArea())
            .navigationTitle("Nieuw profiel")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuleer") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Opslaan") {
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

private struct EditProfileEmojiSheet: View {
    @EnvironmentObject var hubStore: MediaHubStore
    @Environment(\.dismiss) var dismiss
    let profileId: String
    let theme: AppTheme
    @Binding var defaultProfileId: String
    @Binding var autoSelectDefault: Bool

    @State private var selectedEmoji = "🦊"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if let profile = hubStore.profiles.first(where: { $0.id == profileId }) {
                        Circle()
                            .fill(Color(hex: profile.avatarColorHex))
                            .frame(width: 96, height: 96)
                            .overlay(Text(selectedEmoji).font(.system(size: 48)))

                        Text(profile.name)
                            .font(.title3.bold())
                            .foregroundStyle(.white)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 12)], spacing: 12) {
                            ForEach(ProfileAvatarStore.availableEmojis, id: \.self) { emoji in
                                Button {
                                    selectedEmoji = emoji
                                    ProfileAvatarStore.setEmoji(emoji, for: profileId)
                                } label: {
                                    Text(emoji)
                                        .font(.title2)
                                        .frame(width: 52, height: 52)
                                        .background(selectedEmoji == emoji ? theme.accent.opacity(0.3) : Color.white.opacity(0.06))
                                        .clipShape(Circle())
                                        .overlay(
                                            Circle().stroke(selectedEmoji == emoji ? theme.accent : Color.clear, lineWidth: 2)
                                        )
                                }
                                #if os(tvOS)
                                .buttonStyle(.card)
                                #else
                                .buttonStyle(.plain)
                                #endif
                            }
                        }

                        Button {
                            defaultProfileId = profileId
                            autoSelectDefault = true
                        } label: {
                            HStack {
                                Image(systemName: defaultProfileId == profileId ? "checkmark.circle.fill" : "circle")
                                Text(defaultProfileId == profileId ? "Dit is je standaard profiel" : "Instellen als standaard profiel")
                                Spacer()
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(defaultProfileId == profileId ? theme.accent : .white)
                            .padding(14)
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        #if os(tvOS)
                        .buttonStyle(.card)
                        #else
                        .buttonStyle(.plain)
                        #endif

                        if hubStore.profiles.count > 1 {
                            Button(role: .destructive) {
                                hubStore.deleteProfile(profile)
                                dismiss()
                            } label: {
                                Label("Profiel verwijderen", systemImage: "trash")
                                    .frame(maxWidth: .infinity)
                                    .padding(12)
                                    .background(Color.red.opacity(0.15))
                                    .foregroundStyle(.red)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            #if os(tvOS)
                            .buttonStyle(.card)
                            #else
                            .buttonStyle(.plain)
                            #endif
                        }
                    }
                }
                .padding()
            }
            .background(Color(hex: "#0A0F14").ignoresSafeArea())
            .navigationTitle("Profiel bewerken")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Klaar") { dismiss() }
                }
            }
            .onAppear {
                if let profile = hubStore.profiles.first(where: { $0.id == profileId }) {
                    selectedEmoji = ProfileAvatarStore.emoji(for: profile.id, fallbackName: profile.name)
                }
            }
        }
    }
}

import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case mediaHub = "MediaHub"
    case midnight = "Midnight"
    case ocean = "Ocean"
    case sunset = "Sunset"
    case emerald = "Emerald"

    var id: String { rawValue }

    var background: Color {
        switch self {
        case .mediaHub: return Color(red: 11/255, green: 15/255, blue: 25/255)   // #0B0F19
        case .midnight: return Color(red: 8/255, green: 8/255, blue: 12/255)
        case .ocean:    return Color(red: 7/255, green: 19/255, blue: 32/255)
        case .sunset:   return Color(red: 20/255, green: 12/255, blue: 18/255)
        case .emerald:  return Color(red: 9/255, green: 20/255, blue: 16/255)
        }
    }

    var cardBackground: Color {
        switch self {
        case .mediaHub: return Color.white.opacity(0.10)
        case .midnight: return Color(red: 18/255, green: 18/255, blue: 24/255)
        case .ocean:    return Color(red: 14/255, green: 32/255, blue: 50/255)
        case .sunset:   return Color(red: 34/255, green: 20/255, blue: 30/255)
        case .emerald:  return Color(red: 16/255, green: 34/255, blue: 28/255)
        }
    }

    var accent: Color {
        switch self {
        case .mediaHub: return Color(red: 45/255, green: 212/255, blue: 191/255) // Mintgroen
        case .midnight: return Color.white
        case .ocean:    return Color(red: 56/255, green: 189/255, blue: 248/255)
        case .sunset:   return Color(red: 251/255, green: 146/255, blue: 60/255)
        case .emerald:  return Color(red: 52/255, green: 211/255, blue: 153/255)
        }
    }
}

struct MHSectionHeader: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.top, 8)
    }
}

struct MHCardRow: View {
    let icon: String
    let title: String
    var value: String? = nil
    var showChevron: Bool = true
    let theme: AppTheme
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(isFocused ? Color.black : .white)
                .frame(width: 24)

            Text(title)
                .font(.body.weight(.medium))
                .foregroundStyle(isFocused ? Color.black : .white)

            Spacer()

            if let value = value {
                Text(value)
                    .font(.subheadline)
                    .foregroundStyle(isFocused ? Color.black.opacity(0.6) : .white.opacity(0.6))
            }

            if showChevron {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isFocused ? Color.black.opacity(0.6) : .white.opacity(0.6))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(isFocused ? Color.white : theme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

extension View {
    @ViewBuilder
    func mhDisableNativeFocusEffect() -> some View {
        #if os(tvOS)
        if #available(tvOS 17.0, *) {
            self.focusEffectDisabled(true)
        } else {
            self
        }
        #else
        self
        #endif
    }
}

/// Eigen knopstijl: geen wit tvOS-vlak achter posters en knoppen.
struct MHFlatButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        MHFlatButtonBody(configuration: configuration)
    }
}

private struct MHFlatButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : (isFocused ? 1.02 : 1))
            .brightness(isFocused ? 0.08 : 0)
            .shadow(color: .black.opacity(isFocused ? 0.6 : 0), radius: 18, y: 10)
            .animation(.easeOut(duration: 0.16), value: isFocused)
    }
}

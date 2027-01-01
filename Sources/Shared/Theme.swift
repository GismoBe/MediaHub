import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case mediaHub = "MediaHub"
    case midnight = "Midnight"
    case ocean = "Ocean"
    case sunset = "Sunset"
    case emerald = "Emerald"
    case aurora = "Noorderlicht"
    case christmas = "Kerst"
    case royal = "Paars"
    case cinema = "Bioscoop"
    case black = "Zwart"
    case nebula = "Nebula"
    case lava = "Lava"
    case titanium = "Titanium"
    case rose = "Rosé"
    case neon = "Neon"

    var id: String { rawValue }

    var background: Color {
        switch self {
        case .mediaHub: return Color(red: 11/255, green: 15/255, blue: 25/255)   // #0B0F19
        case .midnight: return Color(red: 8/255, green: 8/255, blue: 12/255)
        case .ocean:    return Color(red: 7/255, green: 19/255, blue: 32/255)
        case .sunset:   return Color(red: 20/255, green: 12/255, blue: 18/255)
        case .emerald:  return Color(red: 9/255, green: 20/255, blue: 16/255)
        case .aurora: return Color(red: 6/255, green: 22/255, blue: 38/255)
        case .christmas: return Color(red: 30/255, green: 8/255, blue: 12/255)
        case .royal: return Color(red: 20/255, green: 10/255, blue: 40/255)
        case .cinema: return Color(red: 18/255, green: 6/255, blue: 8/255)
        case .black: return Color(red: 0/255, green: 0/255, blue: 0/255)
        case .nebula: return Color(hex: "#12082A")
        case .lava: return Color(hex: "#170705")
        case .titanium: return Color(hex: "#101216")
        case .rose: return Color(hex: "#1C0F14")
        case .neon: return Color(hex: "#05070F")
        }
    }

    var gradient: [Color] {
        func c(_ hex: String) -> Color { Color(hex: hex) }
        switch self {
        case .mediaHub:  return [c("#14213F"), c("#080D1C")]
        case .midnight:  return [c("#15151F"), c("#08080C")]
        case .ocean:     return [c("#0B3553"), c("#071320")]
        case .sunset:    return [c("#4A1D3F"), c("#170B12")]
        case .emerald:   return [c("#0F3B2C"), c("#07140F")]
        case .aurora:    return [c("#0B4F4A"), c("#1B1B4B"), c("#060B18")]
        case .christmas: return [c("#5A0F1B"), c("#0E2A1C")]
        case .royal:     return [c("#3B1C71"), c("#10081F")]
        case .cinema:    return [c("#3D0A10"), c("#0C0405")]
        case .black:     return [c("#000000"), c("#000000")]
        case .nebula: return [c("#4C1D95"), c("#1E1B4B"), c("#070616")]
        case .lava: return [c("#7C2D12"), c("#3B0A0A"), c("#0C0403")]
        case .titanium: return [c("#3A404B"), c("#181B21"), c("#0A0B0E")]
        case .rose: return [c("#6B2D45"), c("#2A141E"), c("#100A0D")]
        case .neon: return [c("#0E2A47"), c("#1A0B2E"), c("#030409")]
        }
    }

    var hasSnow: Bool {
        [.mediaHub, .aurora, .christmas].contains(self)
    }

    var cardBackground: Color {
        switch self {
        case .mediaHub: return Color.white.opacity(0.10)
        case .midnight: return Color(red: 18/255, green: 18/255, blue: 24/255)
        case .ocean:    return Color(red: 14/255, green: 32/255, blue: 50/255)
        case .sunset:   return Color(red: 34/255, green: 20/255, blue: 30/255)
        case .emerald:  return Color(red: 16/255, green: 34/255, blue: 28/255)
        case .aurora: return Color(red: 22/255, green: 40/255, blue: 58/255)
        case .christmas: return Color(red: 52/255, green: 20/255, blue: 24/255)
        case .royal: return Color(red: 40/255, green: 24/255, blue: 66/255)
        case .cinema: return Color(red: 38/255, green: 18/255, blue: 20/255)
        case .black: return Color(red: 20/255, green: 20/255, blue: 20/255)
        case .nebula: return Color(hex: "#261850")
        case .lava: return Color(hex: "#33150F")
        case .titanium: return Color(hex: "#22262E")
        case .rose: return Color(hex: "#34202A")
        case .neon: return Color(hex: "#121A30")
        }
    }

    var accent: Color {
        switch self {
        case .mediaHub: return Color(red: 45/255, green: 212/255, blue: 191/255) // Mintgroen
        case .midnight: return Color.white
        case .ocean:    return Color(red: 56/255, green: 189/255, blue: 248/255)
        case .sunset:   return Color(red: 251/255, green: 146/255, blue: 60/255)
        case .emerald:  return Color(red: 52/255, green: 211/255, blue: 153/255)
        case .aurora: return Color(red: 94/255, green: 234/255, blue: 212/255)
        case .christmas: return Color(red: 250/255, green: 204/255, blue: 21/255)
        case .royal: return Color(red: 192/255, green: 132/255, blue: 252/255)
        case .cinema: return Color(red: 248/255, green: 113/255, blue: 113/255)
        case .black: return Color(red: 255/255, green: 255/255, blue: 255/255)
        case .nebula: return Color(hex: "#A78BFA")
        case .lava: return Color(hex: "#FF6B35")
        case .titanium: return Color(hex: "#CBD5E1")
        case .rose: return Color(hex: "#F9A8B8")
        case .neon: return Color(hex: "#22F5E0")
        }
    }
}

struct MHSectionHeader: View {
    let title: String

    var body: some View {
        HStack(spacing: 12) {
            Capsule().fill(Color.white).frame(width: 6, height: 28)
            Text(tr(title).uppercased()).font(.caption.weight(.heavy)).tracking(2)
            Rectangle().fill(Color.white.opacity(0.15)).frame(height: 1)
        }
        .foregroundStyle(.white)
        .padding(.top, 18)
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

            Text(tr(title))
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

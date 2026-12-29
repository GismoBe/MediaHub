import SwiftUI

/// Top 10-rij met grote cijfers naast de posters.
struct Top10Row: View {
    let items: [MediaItem]
    @ObservedObject var cinemeta: CinemetaService

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("TOP 10")
                .font(.system(size: 36, weight: .heavy))
                .foregroundStyle(.white)
                .padding(.horizontal, 40)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 30) {
                    ForEach(Array(items.prefix(10).enumerated()), id: \.element.id) { index, item in
                        HStack(alignment: .bottom, spacing: -18) {
                            Text("\(index + 1)")
                                .font(.system(size: 220, weight: .black, design: .rounded))
                                .foregroundStyle(LinearGradient(colors: [.white, .white.opacity(0.2)],
                                                                startPoint: .top, endPoint: .bottom))
                                .fixedSize()
                                .frame(height: 430, alignment: .bottom)
                            MHPosterLink(item: item, cinemeta: cinemeta)
                        }
                    }
                }
                .padding(.horizontal, 40)
                .padding(.vertical, 30)
            }
            .scrollClipDisabled()
            #if os(tvOS)
            .focusSection()
            #endif
        }
    }
}

/// Het officiële titellogo van de film, met gewone tekst als er geen is.
struct TitleLogo: View {
    let item: MediaItem
    let fontSize: CGFloat

    var body: some View {
        AsyncImage(url: item.id.hasPrefix("tt")
                   ? URL(string: "https://images.metahub.space/logo/medium/\(item.id)/img") : nil) { image in
            image.resizable()
                .scaledToFit()
                .frame(maxWidth: fontSize * 9, maxHeight: fontSize * 2.6, alignment: .bottomLeading)
                .shadow(color: .black.opacity(0.7), radius: 12)
        } placeholder: {
            Text(item.name.uppercased())
                .font(.system(size: fontSize, weight: .heavy))
                .foregroundStyle(.white)
                .lineLimit(2)
        }
    }
}

/// Kwaliteitslabels op basis van de gevonden bestandsnamen.
struct QualityBadges: View {
    let names: [String]
    let has4K: Bool

    private var badges: [String] {
        let words = Set(names.joined(separator: " ").uppercased()
            .split { !$0.isLetter && !$0.isNumber && $0 != "+" }.map(String.init))
        var result: [String] = []
        if has4K { result.append("4K") }
        if words.contains("DV") || words.contains("DOVI") { result.append("DOLBY VISION") }
        if !words.isDisjoint(with: ["HDR", "HDR10", "HDR10+"]) { result.append("HDR") }
        if words.contains("ATMOS") { result.append("ATMOS") }
        return result
    }

    var body: some View {
        HStack(spacing: 10) {
            ForEach(badges, id: \.self) { badge in
                Text(badge)
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(.white.opacity(0.7), lineWidth: 2))
            }
        }
    }
}

/// Kort openingsscherm met je logo.
struct SplashView: View {
    @State private var visible = true
    @State private var zoom = false

    var body: some View {
        ZStack {
            if visible {
                ZStack {
                    Color(hex: "#0E121B").ignoresSafeArea()
                    MHBundleImage(name: "mh_logo_header")
                        .scaledToFit()
                        .contrast(1.25)
                        .blendMode(.screen)
                        .frame(width: 700)
                        .scaleEffect(zoom ? 1.06 : 0.9)
                }
                .transition(.opacity)
            }
        }
        .allowsHitTesting(false)
        .task {
            withAnimation(.easeOut(duration: 1.4)) { zoom = true }
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(.easeIn(duration: 0.4)) { visible = false }
        }
    }
}

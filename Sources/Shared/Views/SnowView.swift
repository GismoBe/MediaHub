import SwiftUI
import CoreImage

/// Zacht vallende sneeuw achter de inhoud.
struct SnowView: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                for i in 0..<90 {
                    let n = Double(i)
                    let x = (n * 0.6180339).truncatingRemainder(dividingBy: 1) * size.width
                        + sin(t * 0.4 + n) * 20
                    let speed = 14 + Double(i % 5) * 6
                    let y = (n * 97 + t * speed).truncatingRemainder(dividingBy: max(size.height, 1))
                    let r = 2 + Double(i % 3) * 1.5
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)),
                                 with: .color(.white.opacity(0.35)))
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Gedeelde achtergrond: verloop met een gloed in de accentkleur en sneeuw.
struct MHBackground: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue

    var body: some View {
        MHThemeBackdrop(theme: AppTheme(rawValue: appThemeRaw) ?? .mediaHub)
    }
}

struct MHThemeBackdrop: View {
    let theme: AppTheme

    var body: some View {
        ZStack {
            LinearGradient(colors: theme.gradient, startPoint: .top, endPoint: .bottom)
            Color.black.opacity(0.35)
            if theme != .black {
                RadialGradient(colors: [theme.accent.opacity(0.22), .clear],
                               center: .topTrailing, startRadius: 0, endRadius: 1100)
            }
            if theme.hasSnow && [12, 1, 2].contains(Calendar.current.component(.month, from: Date())) { SnowView() }
        }
        .ignoresSafeArea()
    }
}

/// Voor schermen onder de menubalk: op Apple TV tekent de balk de achtergrond al.
struct MHTabBackground: View {
    var body: some View {
        #if os(tvOS)
        Color.clear
        #else
        MHBackground()
        #endif
    }
}

/// Kleurt de achtergrond mee met de hoofdkleur van de poster.
struct MHPosterTint: View {
    let url: String?
    @State private var color = Color.clear

    var body: some View {
        LinearGradient(colors: [.clear, color.opacity(0.65)], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .task(id: url) {
                color = .clear
                guard let link = URL(string: url ?? ""),
                      let (data, _) = try? await URLSession.shared.data(from: link),
                      let image = CIImage(data: data),
                      let output = CIFilter(name: "CIAreaAverage", parameters: [
                        kCIInputImageKey: image, kCIInputExtentKey: CIVector(cgRect: image.extent)])?.outputImage
                else { return }
                var p = [UInt8](repeating: 0, count: 4)
                CIContext().render(output, toBitmap: &p, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                                   format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
                withAnimation(.easeIn(duration: 0.6)) {
                    color = Color(red: Double(p[0]) / 255, green: Double(p[1]) / 255, blue: Double(p[2]) / 255)
                }
            }
    }
}

/// Openingsanimatie: een lijn tekent een scherm, daarna verschijnt het logo.
struct MHSplash<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = false
    @State private var opened = false
    @State private var logo = false
    @State private var words = false
    @State private var done = false

    var body: some View {
        ZStack {
            content().disabled(!done)
            if !done {
                intro.transition(.opacity)
            }
        }
        .task { await play() }
    }

    private var intro: some View {
        GeometryReader { geo in
            let u = min(geo.size.width / 1920, geo.size.height / 700)
            ZStack {
                LinearGradient(colors: [Color(hex: "#0C1E4E"), Color(hex: "#040818")],
                               startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [Color(hex: "#1D5BD0").opacity(logo ? 0.55 : 0.2), .clear],
                               center: .center, startRadius: 0, endRadius: 900 * u)

                RoundedRectangle(cornerRadius: 48 * u, style: .continuous)
                    .trim(from: 0, to: drawn ? 1 : 0)
                    .stroke(LinearGradient(colors: [Color(hex: "#2DD4BF"), .white],
                                           startPoint: .leading, endPoint: .trailing),
                            style: StrokeStyle(lineWidth: 5 * u, lineCap: .round))
                    .frame(width: (opened ? 1500 : 360) * u, height: (opened ? 760 : 300) * u)
                    .opacity(opened ? 0 : 1)

                HStack(spacing: 34 * u) {
                    MHBundleImage(name: "mh_logo_mark")
                        .scaledToFit()
                        .frame(height: 210 * u)
                        .scaleEffect(logo ? 1 : 0.6)
                        .shadow(color: Color(hex: "#2DD4BF").opacity(0.6), radius: 40 * u)
                    if words {
                        MHBundleImage(name: "mh_logo_text")
                            .scaledToFit()
                            .frame(height: 130 * u)
                            .transition(.move(edge: .leading).combined(with: .opacity))
                    }
                }
                .opacity(logo ? 1 : 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    private func play() async {
        if reduceMotion {
            logo = true
            words = true
            await pause(1.2)
        } else {
            withAnimation(.easeInOut(duration: 0.9)) { drawn = true }
            await pause(0.9)
            withAnimation(.easeOut(duration: 0.6)) { opened = true }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) { logo = true }
            await pause(0.5)
            withAnimation(.easeOut(duration: 0.6)) { words = true }
            await pause(1.4)
        }
        withAnimation(.easeInOut(duration: 0.5)) { done = true }
    }
}

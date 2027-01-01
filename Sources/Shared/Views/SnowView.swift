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

/// Korte openingsanimatie met het logo.
struct MHSplash<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @State private var shown = false
    @State private var done = false

    var body: some View {
        ZStack {
            content().disabled(!done)
            if !done {
                ZStack {
                    Color(red: 0.03, green: 0.05, blue: 0.09).ignoresSafeArea()
                    Label("MediaHub", systemImage: "play.circle.fill")
                        .font(.system(size: 64, weight: .heavy))
                        .foregroundStyle(.white)
                        .scaleEffect(shown ? 1 : 0.8)
                        .opacity(shown ? 1 : 0)
                }
                .transition(.opacity)
            }
        }
        .task {
            withAnimation(.easeOut(duration: 0.8)) { shown = true }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            withAnimation(.easeInOut(duration: 0.5)) { done = true }
        }
    }
}

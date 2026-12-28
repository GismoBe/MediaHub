import SwiftUI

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

/// Gedeelde achtergrond: blauw verloop met sneeuw.
struct MHBackground: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.mediaHub.rawValue

    var body: some View {
        let theme = AppTheme(rawValue: appThemeRaw) ?? .mediaHub
        ZStack {
            LinearGradient(colors: theme.gradient, startPoint: .top, endPoint: .bottom)
            if theme.hasSnow { SnowView() }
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

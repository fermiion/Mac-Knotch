import SwiftUI

/// The two strokes of the app mark, extended past the edges of the preview.
struct KnotchBackdrop: View {
    static let aqua = Color(red: 0.35, green: 0.94, blue: 0.87)
    static let violet = Color(red: 0.68, green: 0.53, blue: 1)

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let bounds = CGRect(origin: .zero, size: size)
            context.fill(
                Path(bounds),
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.03, green: 0.19, blue: 0.23),
                        Color(red: 0.045, green: 0.06, blue: 0.12),
                        Color(red: 0.13, green: 0.08, blue: 0.24),
                    ]),
                    startPoint: .zero, endPoint: CGPoint(x: w, y: h)))

            func fold(right: Bool, tint: Color, shade: Color) {
                func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                    CGPoint(x: (right ? 1 - x : x) * w, y: y * h)
                }
                let crest: CGFloat = right ? 0.05 : 0.22
                var ribbon = Path()
                ribbon.move(to: point(-0.04, 1.12))
                ribbon.addCurve(
                    to: point(0.106, crest),
                    control1: point(0.028, 1), control2: point(0.046, crest))
                ribbon.addCurve(
                    to: point(0.39, 1.18),
                    control1: point(0.18, crest), control2: point(0.204, 1.3))
                context.stroke(
                    ribbon,
                    with: .linearGradient(
                        Gradient(colors: [shade, tint, tint.opacity(0.08), .clear]),
                        startPoint: point(0, 0), endPoint: point(0.33, 0)), lineWidth: 1.3)
                ribbon.addCurve(
                    to: point(0.092, crest + 0.29),
                    control1: point(0.15, 1.33), control2: point(0.16, crest + 0.29))
                ribbon.addCurve(
                    to: point(-0.04, 1.12),
                    control1: point(0.052, crest + 0.29), control2: point(0.034, 1.31))
                context.fill(
                    ribbon,
                    with: .linearGradient(
                        Gradient(colors: [tint, shade.opacity(0.66), shade.opacity(0.04)]),
                        startPoint: point(0.08, crest), endPoint: point(0.18, 1.04)))

                var sweep = Path()
                sweep.move(to: point(-0.03, 0.23))
                sweep.addCurve(
                    to: point(0.33, 1.12),
                    control1: point(0.04, 1.38), control2: point(0.13, 0.48))
                context.stroke(
                    sweep,
                    with: .linearGradient(
                        Gradient(colors: [tint, tint.opacity(0)]),
                        startPoint: point(0, 0), endPoint: point(0.29, 0)), lineWidth: 1)
                sweep.addLine(to: point(-0.03, 1.12))
                context.fill(
                    sweep,
                    with: .linearGradient(
                        Gradient(colors: [tint.opacity(0.72), .clear]),
                        startPoint: point(0, 0.6), endPoint: point(0.08, 1.1)))
            }
            fold(right: false, tint: Self.aqua, shade: .blue)
            fold(right: true, tint: Self.violet, shade: .purple)
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

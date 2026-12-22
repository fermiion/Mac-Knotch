import SwiftUI

struct AudioPanel: View {
    @EnvironmentObject private var store: Store
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @ObservedObject var sys: SystemInfo
    private let outline = RoundedRectangle(cornerRadius: 20, style: .continuous)
    private var solid: Bool {
        store.prefs.solidGlass == true || reduceTransparency || contrast == .increased
    }

    @ViewBuilder private var backdrop: some View {
        if solid {
            GlassSurface(shape: outline, solid: true)
        } else {
            ZStack {
                Frost().opacity(0.62)
                #if compiler(>=6.2)
                if #available(macOS 26.0, *) {
                    outline.fill(.black.opacity(0.18)).glassEffect(.clear, in: outline)
                } else {
                    outline.fill(.black.opacity(0.26))
                }
                #else
                outline.fill(.black.opacity(0.26))
                #endif
                outline.fill(.linearGradient(colors: [.white.opacity(0.09), .clear, .black.opacity(0.12)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                outline.strokeBorder(.white.opacity(0.23), lineWidth: 1)
            }.clipShape(outline).allowsHitTesting(false)
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: Tool.audio.icon).frame(width: 27, height: 27)
                    .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
                    .accessibilityHidden(true)
                Text(Tool.audio.rawValue).font(.system(size: 15, weight: .bold))
                Spacer()
                Glyph("slider.horizontal.3", "Settings", size: 26) { store.route(.settings) }
                Glyph("xmark", "Close", size: 24, bg: .white.opacity(0.14)) { store.closePanel(.audio) }
            }
            VolumeView(sys: sys, floating: true)
        }
        .padding(.horizontal, 14).frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(backdrop).knotchStyle()
    }
}

struct GlassVolumeSlider: View {
    @Binding var value: Double
    private static let radius: CGFloat = 9

    static func level(at x: CGFloat, width: CGFloat) -> Double {
        min(1, max(0, (x - radius) / max(1, width - 2 * radius)))
    }

    private func adjust(_ delta: Double) { value = min(1, max(0, value + delta)) }

    var body: some View {
        GeometryReader { geometry in
            let radius = Self.radius
            let x = radius + (geometry.size.width - 2 * radius) * min(1, max(0, value))
            ZStack(alignment: .leading) {
                Capsule().fill(.black.opacity(0.24)).overlay {
                    LinearGradient(colors: [.white.opacity(0.21), .clear, .white.opacity(0.15)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .overlay(alignment: .leading) {
                    LinearGradient(colors: [.white, .white.opacity(0.64), .white.opacity(0.86)],
                                   startPoint: .top, endPoint: .bottom).frame(width: x)
                }
                .clipShape(Capsule()).overlay(Capsule().strokeBorder(.white.opacity(0.32), lineWidth: 0.8))
                .frame(height: 9)
                Circle().fill(.thinMaterial)
                    .overlay(Circle().fill(.linearGradient(colors: [.white, .white.opacity(0.45), .white.opacity(0.76)],
                                                           startPoint: .topLeading, endPoint: .bottomTrailing)))
                    .overlay(Circle().strokeBorder(.white.opacity(0.82)))
                    .frame(width: radius * 2, height: radius * 2)
                    .shadow(color: .black.opacity(0.26), radius: 2, y: 1).offset(x: x - radius)
            }
            .frame(maxHeight: .infinity).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged {
                value = Self.level(at: $0.location.x, width: geometry.size.width)
            })
        }
        .frame(width: 196, height: 26).focusable()
        .onMoveCommand { direction in
            switch direction {
            case .left, .down: adjust(-0.05)
            case .right, .up: adjust(0.05)
            default: break
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Volume").accessibilityValue(value.formatted(.percent.precision(.fractionLength(0))))
        .accessibilityAdjustableAction { direction in adjust(direction == .increment ? 0.05 : -0.05) }
    }
}

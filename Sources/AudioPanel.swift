import SwiftUI

struct AudioPanel: View {
    @EnvironmentObject private var store: Store
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    let sys: SystemInfo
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
            VolumeView(output: sys.output, floating: true)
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

    @FocusState private var focused: Bool
    @GestureState private var dragging = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.reducedPressMotion) private var appReduce

    var body: some View {
        GeometryReader { geometry in
            let radius = Self.radius
            let x = radius + (geometry.size.width - 2 * radius) * min(1, max(0, value))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.white.opacity(focused ? 0.26 : 0.17))
                    .overlay(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.93)).frame(width: x)
                    }
                    .frame(height: dragging ? 7 : 6)
                Circle()
                    .fill(.linearGradient(colors: [.white, Color(white: 0.90)],
                                          startPoint: .top, endPoint: .bottom))
                    .overlay(Circle().strokeBorder(.white.opacity(0.80), lineWidth: 0.8))
                    .frame(width: 16, height: 16)
                    .shadow(color: .black.opacity(0.30), radius: 2, y: 1)
                    .scaleEffect(dragging ? 1.12 : 1)
                    .offset(x: x - 8)
            }
            .frame(maxHeight: .infinity).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .updating($dragging) { _, state, _ in state = true }
                .onChanged { point in
                    focused = true
                    value = Self.level(at: point.location.x, width: geometry.size.width)
                }
                .onEnded { point in
                    value = Self.level(at: point.location.x, width: geometry.size.width)
                })
            .animation(dragging || reduceMotion || appReduce ? nil : .easeOut(duration: 0.10), value: value)
        }
        .frame(width: 204, height: 26)
        .focusable().focused($focused).focusEffectDisabled()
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

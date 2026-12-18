import AppKit
import SwiftUI

private struct ShelfControls: EnvironmentKey {
    static let defaultValue = false
}

private struct ReducedPressMotion: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var shelfControls: Bool {
        get { self[ShelfControls.self] }
        set { self[ShelfControls.self] = newValue }
    }
    var reducedPressMotion: Bool {
        get { self[ReducedPressMotion.self] }
        set { self[ReducedPressMotion.self] = newValue }
    }
}

struct Press: ButtonStyle {
    @Environment(\.shelfControls) private var shelf
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.reducedPressMotion) private var appReduce
    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        let still = reduce || appReduce
        return configuration.label
            .opacity(shelf && down ? 0.62 : 1)
            .overlay {
                if !shelf {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(.white.opacity(down ? 0.14 : 0))
                        .allowsHitTesting(false)
                }
            }
            .scaleEffect(down && !still ? 0.90 : 1)
            .animation(
                still
                    ? nil
                    : down
                        ? .easeOut(duration: 0.065)
                        : .spring(response: 0.24, dampingFraction: 0.70).delay(0.045), value: down
            )
            // Keep the hit area fixed while the visible label compresses.
            .contentShape(Rectangle())
    }
}
struct Glyph: View {
    @Environment(\.shelfControls) private var shelf
    let icon: String
    let hint: String
    var color: Color
    var size: CGFloat
    var bg: Color
    let action: () -> Void
    @LocalState private var hover = false
    init(
        _ icon: String, _ hint: String, color: Color = .white, size: CGFloat = 30, bg: Color = .clear,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.hint = hint
        self.color = color
        self.size = size
        self.bg = bg
        self.action = action
    }
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: size * 0.45, weight: .semibold))
                .foregroundStyle(color).frame(width: size, height: size)
                .background(hover && !shelf ? .white.opacity(0.18) : bg, in: Circle())
                .contentShape(Rectangle())
        }.buttonStyle(Press()).help(hint).accessibilityLabel(hint)
            .onHover { hover = $0 }.animation(.easeOut(duration: 0.13), value: hover)
    }
}
struct Pill: View {
    var text: String
    var icon: String
    var tint: Color
    let action: () -> Void
    init(_ text: String, _ icon: String, tint: Color = .iris, action: @escaping () -> Void) {
        self.text = text
        self.icon = icon
        self.tint = tint
        self.action = action
    }
    var body: some View {
        Button(action: action) {
            Label(text, systemImage: icon).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                .foregroundStyle(tint).padding(.horizontal, 12).frame(height: 30).background(
                    tint.opacity(0.10), in: Capsule())
        }.buttonStyle(Press())
    }
}
struct Cap: View {
    let text: String
    let tint: Color
    init(_ text: String, _ tint: Color = .subtle) {
        self.text = text
        self.tint = tint
    }
    var body: some View {
        Text(text.uppercased()).tracking(1.05).font(.system(size: 10, weight: .bold)).foregroundStyle(tint)
            .lineLimit(1)
    }
}
struct Blank: View {
    var icon: String
    var title: String
    var subtitle: String
    var tint: Color = .iris
    var body: some View {
        VStack(spacing: 9) {
            Image(systemName: icon).font(.system(size: 28, weight: .medium)).foregroundStyle(tint).padding(
                .bottom, 3)
            Text(title).font(.system(size: 16, weight: .semibold))
            Text(subtitle).font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .lineSpacing(3)
        }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(16)
    }
}
extension View {
    func plate(_ radius: CGFloat = 16, _ tint: Color = .white) -> some View {
        background(tint.opacity(0.055), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
    func knotchStyle() -> some View {
        font(.system(size: 13, weight: .medium)).foregroundStyle(.white).tint(Color.apricot).buttonStyle(
            Press()
        )
        .environment(\.colorScheme, .dark)
    }
    func surface(_ radius: CGFloat = 26) -> some View {
        background(Color.ink)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(.white.opacity(0.14))
                    .allowsHitTesting(false)
            )
            .knotchStyle()
    }
}
struct Header: View {
    @EnvironmentObject var s: Store
    var tool: Tool
    var name: String? = nil
    var dismiss: (() -> Void)? = nil
    var body: some View {
        HStack(spacing: 10) {
            Art(tool: tool, size: 27)
            Text(name ?? tool.rawValue).font(.system(size: 16, weight: .bold))
            Spacer()
            if tool != .settings {
                Glyph("gearshape", "Settings", color: .subtle, size: 26) { s.route(.settings) }
            }
            Glyph("xmark", "Close", color: .white.opacity(0.76), size: 25, bg: .tracery) {
                if let dismiss { dismiss() } else { s.closePanel(tool) }
            }
        }
    }
}
struct Meter: View {
    let value: Double
    var tint: Color = .sea
    var height: CGFloat = 5
    var body: some View {
        GeometryReader { proxy in
            Capsule().fill(.white.opacity(0.13)).overlay(alignment: .leading) {
                Capsule().fill(tint).frame(width: proxy.size.width * max(0, min(1, value)))
            }
        }.frame(height: height)
    }
}
struct Orb: View {
    var percent: Double
    var tint: Color
    var body: some View {
        Circle().stroke(tint.opacity(0.18), lineWidth: 4)
            .overlay(
                Circle().trim(from: 0, to: min(1, max(0, percent))).stroke(
                    tint, style: StrokeStyle(lineWidth: 4, lineCap: .round)
                ).rotationEffect(.degrees(-90)))
    }
}
struct Bars: View {
    let playing: Bool
    var tint: Color = .rose
    @EnvironmentObject var s: Store
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !playing || s.reduce)) { context in
            let t = playing && !s.reduce ? context.date.timeIntervalSinceReferenceDate : 0
            HStack(alignment: .center, spacing: 2) {
                ForEach(0..<5, id: \.self) { i in
                    let h = 4 + 12 * abs(sin(t * (4 + Double(i)) + Double(i) * 0.69))
                    Capsule().fill(tint).frame(width: 2.5, height: playing ? h : 4)
                }
            }.frame(height: 18)
        }
    }
}
struct Emblem: View {
    var side: CGFloat = 40
    var body: some View {
        Art(tool: .launcher, size: side * 1.22, logo: true).frame(width: side, height: side)
    }
}
struct ToolTile: View {
    @EnvironmentObject var s: Store
    var tool: Tool
    var compact = false
    @LocalState private var hovered = false
    var body: some View {
        Button {
            s.route(tool)
        } label: {
            VStack(spacing: compact ? 5 : 8) {
                Image(
                    systemName: (tool == .memo && s.recording || tool == .record && s.screencasting)
                        ? "stop.circle.fill" : tool.icon
                )
                .font(.system(size: compact ? 16 : 20, weight: .medium)).foregroundStyle(tool.tint)
                .frame(height: compact ? 19 : 23)
                Text(
                    tool == .record && s.screencasting
                        ? "Stop capture"
                        : tool == .memo && s.recording
                            ? "Stop memo" : tool == .awake && s.awake ? "Allow sleep" : tool.rawValue
                )
                .font(.system(size: compact ? 10 : 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
            }.frame(maxWidth: .infinity).frame(height: compact ? 59 : 74)
                .background(hovered ? tool.tint.opacity(0.2) : .clear, in: RoundedRectangle(cornerRadius: 15))
                .plate(15, tool.tint).contentShape(Rectangle())
        }.buttonStyle(Press()).onHover { hovered = $0 }.animation(s.quick, value: hovered)
    }
}
// Name the property-wrapper type explicitly so this also builds with command-line-only SDKs.
typealias LocalState<T> = SwiftUI.State<T>

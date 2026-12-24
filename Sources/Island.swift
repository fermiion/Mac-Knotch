import AppKit
import SwiftUI

struct IslandShape: Shape {
    var pill: Bool
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        if pill { return RoundedRectangle(cornerRadius: min(30, h / 2), style: .continuous).path(in: rect) }
        let ear = min(22, h * 0.19)
        let r = min(35, h * 0.33)
        var p = Path()
        p.move(to: .zero)
        p.addQuadCurve(to: CGPoint(x: ear, y: ear), control: CGPoint(x: ear, y: 0))
        p.addLine(to: CGPoint(x: ear, y: h - r))
        p.addCurve(
            to: CGPoint(x: ear + r, y: h), control1: CGPoint(x: ear, y: h - r * 0.34),
            control2: CGPoint(x: ear + r * 0.34, y: h))
        p.addLine(to: CGPoint(x: w - ear - r, y: h))
        p.addCurve(
            to: CGPoint(x: w - ear, y: h - r), control1: CGPoint(x: w - ear - r * 0.34, y: h),
            control2: CGPoint(x: w - ear, y: h - r * 0.34))
        p.addLine(to: CGPoint(x: w - ear, y: ear))
        p.addQuadCurve(to: CGPoint(x: w, y: 0), control: CGPoint(x: w - ear, y: 0))
        p.closeSubpath()
        return p
    }
}
@MainActor final class IslandState: ObservableObject {
    @Published var expanded = false {
        didSet { if !expanded && upNext { upNext = false } }
    }
    @Published var upNext = false
    @Published var pinned = false
    @Published var page = Page.home {
        didSet { if page != .home && upNext { upNext = false } }
    }
    @Published var targeted = false
    @Published var over = false
    var pill = false
    var safeWidth: CGFloat = 172
    // Only the cutout, or a thin top-edge strip on displays without one.
    var cutoutSize: CGSize = .zero
    var idleTarget: CGSize {
        cutoutSize.width > 0 ? cutoutSize : CGSize(width: min(120, width), height: 5)
    }
    func containsIdle(x: CGFloat, depth: CGFloat) -> Bool {
        depth >= 0 && depth <= idleTarget.height && abs(x) <= idleTarget.width / 2
    }
    var refreshPointer: () -> Void = {}
    var bar: CGFloat = 34
    var width: CGFloat = 734
    var top: CGFloat { pill ? 6 : 0 }
    var windowHeight: CGFloat { height(for: .widgets) + top + 112 }
    var dockGap: CGFloat { 9 }
    var hoverLift: CGFloat { over ? 1 : 0 }

    func span(for page: Page, compact: Bool = true) -> CGFloat {
        switch page {
        case .home: min(width, compact ? (pill ? 348 : 392) : 700)
        case .tray: min(width, pill ? 500 : 544)
        case .widgets: min(width, pill ? 490 : 534)
        case .clipboard: min(width, pill ? 515 : 559)
        }
    }
    func height(for page: Page, compact: Bool = true) -> CGFloat {
        switch page {
        case .home: upNext ? max(264, bar + 230) : bar + (compact ? 114 : 128)
        case .tray: max(264, bar + 230)
        case .widgets: max(264, bar + 230)
        case .clipboard: max(207, bar + 173)
        }
    }
    func ownsScroll(depth: CGFloat, compact: Bool) -> Bool {
        guard expanded, depth <= height(for: page, compact: compact) else { return false }
        if page == .tray { return depth >= 46 }
        return page == .home && upNext && depth >= bar + (compact ? 104 : 112)
    }
    func containsExpanded(x: CGFloat, depth: CGFloat, compact: Bool) -> Bool {
        guard depth >= 0 else { return false }
        let bottom = height(for: page, compact: compact)
        if depth > bottom {
            return depth <= bottom + dockGap + 32 && abs(x) <= 96
        }
        let inset: CGFloat = pill ? 0 : min(22, depth)
        return abs(x) <= span(for: page, compact: compact) / 2 - inset
    }
    var openAction: (Page) -> Void = { _ in }
    var closeAction: () -> Void = {}
    func select(_ p: Page) {
        page = p
        openAction(p)
    }
    func changePage(_ delta: Int) {
        let pages = Page.allCases
        let i = pages.firstIndex(of: page) ?? 0
        page = pages[(i + pages.count + delta) % pages.count]
    }
}
struct Album: View {
    @ObservedObject var player: Player
    var size: CGFloat
    var body: some View {
        ZStack {
            if let art = player.cover {
                Image(nsImage: art).resizable().interpolation(.high).scaledToFill()
            } else {
                Art(tool: .music, size: size)
            }
        }.frame(width: size, height: size).clipShape(
            RoundedRectangle(cornerRadius: size * 0.23, style: .continuous))
    }
}
struct Transport: View {
    @ObservedObject var p: Player
    var size: CGFloat = 30
    var body: some View {
        HStack(spacing: size * 0.16) {
            Glyph("backward.fill", "Previous", size: size) { p.skip(-1) }
            Glyph(
                p.active ? "pause.fill" : "play.fill", "Play or pause", size: size + 5,
                bg: .white.opacity(0.15)
            ) { p.toggle() }
            Glyph("forward.fill", "Next", size: size) { p.skip(1) }
        }
    }
}
struct TimerDial: View {
    @ObservedObject var timer: FocusTimer
    var side: CGFloat
    var body: some View {
        ZStack {
            Orb(percent: Double(timer.left) / Double(timer.length), tint: timer.resting ? .sea : .apricot)
            Text(stamp(Double(timer.left))).font(
                .system(size: side * 0.223, weight: .semibold, design: .rounded)
            ).monospacedDigit()
        }.frame(width: side, height: side)
    }
}
struct VolumeView: View {
    @ObservedObject var output: VolumeControl
    var floating = false
    var showLevel = false
    private var level: Binding<Double> {
        Binding(get: { max(0, output.value) }, set: { output.set($0) })
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if showLevel {
                Text("Volume").foregroundStyle(.secondary)
                Text(output.value < 0 ? "—" : output.value.formatted(.percent.precision(.fractionLength(0))))
                    .font(.system(size: 27, weight: .semibold, design: .rounded)).monospacedDigit()
            }
            HStack(spacing: 7) {
                Glyph(output.muted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                      output.muted ? "Unmute" : "Mute", color: floating ? .white : .sky, size: 26) {
                    output.toggleMute()
                }
                if output.value < 0 {
                    Text("Fixed output").font(.caption).foregroundStyle(.secondary)
                } else if floating {
                    GlassVolumeSlider(value: level)
                } else {
                    Slider(value: level, in: 0...1).tint(.white.opacity(0.9)).controlSize(.mini)
                        .frame(maxWidth: 150).accessibilityLabel("Volume")
                }
            }
        }
    }
}
struct StatsList: View {
    @ObservedObject var sys: SystemInfo
    var body: some View {
        VStack(spacing: 8) {
            stat("CPU", sys.cpu, .sea)
            stat("RAM", sys.ram, .sky)
            stat("Disk", sys.disk, .iris)
        }.modifier(MetricsSubscription(system: sys))
    }
    func stat(_ name: String, _ value: Double, _ tint: Color) -> some View {
        HStack(spacing: 7) {
            Text(name).frame(width: 27, alignment: .leading)
            Meter(value: value, tint: tint)
            Text("\(Int(value*100))%").monospacedDigit().frame(width: 32, alignment: .trailing)
        }.font(.system(size: 11, weight: .semibold))
    }
}

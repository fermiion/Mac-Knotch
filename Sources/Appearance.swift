import AppKit
import SwiftUI

@MainActor enum Artwork {
    static let logo: NSImage? = {
        #if VERIFY
            let folder = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("Resources")
        #else
            guard let folder = Bundle.main.resourceURL else { return nil }
        #endif
        return NSImage(contentsOf: folder.appendingPathComponent("MacKnotch.icns"))
    }()
}

/// Render system symbols at their final size so the same tiles work on every display scale.
struct Art: View {
    var tool: Tool
    var size: CGFloat
    var logo = false
    var symbol: String? = nil
    var body: some View {
        Group {
            if logo, let image = Artwork.logo {
                Image(nsImage: image).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
            } else {
                let shape = RoundedRectangle(cornerRadius: size * 0.32, style: .continuous)
                ZStack {
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.105, green: 0.13, blue: 0.19),
                                Color(red: 0.045, green: 0.055, blue: 0.10),
                            ],
                            startPoint: .top, endPoint: .bottom))
                    shape.fill(
                        LinearGradient(
                            colors: [tool.tint.opacity(0.21), .clear],
                            startPoint: .topLeading, endPoint: .bottomTrailing))
                    shape.strokeBorder(tool.tint.opacity(0.28), lineWidth: max(0.5, size * 0.018))
                    Image(systemName: symbol ?? tool.icon)
                        .resizable().scaledToFit()
                        .frame(width: size * 0.58, height: size * 0.54)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [tool.tint, tool.tint.opacity(0.76)], startPoint: .top,
                                endPoint: .bottom))
                }
            }
        }.frame(width: size, height: size).shadow(
            color: .black.opacity(0.26), radius: size * 0.045, y: size * 0.025)
    }
}
struct Frost: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .hudWindow
        v.blendingMode = .behindWindow
        v.appearance = NSAppearance(named: .darkAqua)
        v.state = .active
        v.isEmphasized = true
        return v
    }
    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
struct Glass: View {
    var solid: Bool = false
    var body: some View {
        ZStack {
            #if !VERIFY
                if !solid {
                    Frost().opacity(0.32)
                }
            #endif
            if solid {
                Color.black
            } else {
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0),
                        .init(color: .black, location: 0.48),
                        .init(color: .black.opacity(0.89), location: 0.60),
                        .init(color: .black.opacity(0.55), location: 0.79),
                        .init(color: .black.opacity(0.21), location: 1),
                    ], startPoint: .top, endPoint: .bottom)
                LinearGradient(
                    colors: [.clear, .white.opacity(0.072)], startPoint: .init(x: 0.5, y: 0.79),
                    endPoint: .bottom)
            }
        }.allowsHitTesting(false)
    }
}
struct GlassPill: View {
    var body: some View {
        ZStack {
            #if !VERIFY
                Frost().opacity(0.61)
            #endif
            Color.black.opacity(0.28)
            Color.white.opacity(0.105)
        }.clipShape(Capsule()).overlay(Capsule().strokeBorder(.white.opacity(0.095))).allowsHitTesting(false)
    }
}
struct Wave: View {
    @EnvironmentObject var s: Store
    let playing: Bool
    private static let colors: [Color] = [.orange, .apricot, .white, .white, .sky, .blue]
    var body: some View {
        let animated = playing && !s.reduce
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !animated)) { context in
            let time = animated ? context.date.timeIntervalSinceReferenceDate : 0
            Canvas { drawing, size in
                drawing.opacity = 0.77
                for (i, color) in Self.colors.enumerated() {
                    let phase = time * (4 + Double(i) / 3) + Double(i) * 1.5
                    let h = playing ? 2.4 + abs(sin(phase)) * 10 : 2.5
                    let rect = CGRect(
                        x: 0.8 + Double(i) * 4.2, y: (size.height - h) / 2, width: 2.4, height: h)
                    drawing.fill(Path(roundedRect: rect, cornerRadius: 1.2), with: .color(color))
                }
            }.frame(width: 25, height: 15)
        }
    }
}
struct Scrubber: View {
    @ObservedObject var player: Player
    var large = false
    var tint: Color = Color(white: 0.79)
    @LocalState private var preview: Double?
    @LocalState private var hover = false
    @ObservedObject private var clock: PlaybackClock
    init(player: Player, large: Bool = false, tint: Color = Color(white: 0.79)) {
        self.player = player
        self.clock = player.clock
        self.large = large
        self.tint = tint
    }
    var seconds: Double { preview ?? clock.seconds }
    func time(_ value: Double) -> String {
        let s = Int(max(0, value))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
    var line: some View {
        GeometryReader { g in
            let ratio = min(1, max(0, seconds / max(1, player.duration)))
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(large ? 0.25 : 0.15))
                Capsule().fill(tint).frame(width: max(0, ratio * g.size.width))
            }.frame(height: hover || preview != nil ? 11 : (large ? 6 : 7))
                .frame(maxHeight: .infinity).contentShape(Rectangle())
                .onHover { hover = $0 }
                .gesture(
                    DragGesture(minimumDistance: 0).onChanged { event in
                        preview = player.duration * min(1, max(0, event.location.x / max(1, g.size.width)))
                    }.onEnded { _ in
                        if let preview, player.duration > 0 { player.seek(preview) }
                        preview = nil
                    }
                )
                .animation(.easeOut(duration: 0.15), value: hover)
        }.frame(height: 15)
    }
    var body: some View {
        Group {
            if large {
                VStack(spacing: 5) {
                    line
                    HStack {
                        Text(time(seconds))
                        Spacer()
                        Text("−" + time(player.duration - seconds))
                    }
                }
            } else {
                HStack(spacing: 10) {
                    Text(time(seconds))
                    line
                    Text("−" + time(player.duration - seconds))
                }
            }
        }.font(.system(size: large ? 12 : 10.5, weight: .medium)).monospacedDigit().foregroundStyle(
            .white.opacity(large ? 0.71 : 0.60))
    }
}
struct MediaStrip: View {
    @EnvironmentObject var s: Store
    @ObservedObject var p: Player
    var width: CGFloat
    var compact = false
    var dense: Bool { width < 212 }
    var artSize: CGFloat { compact ? 42 : (width < 165 ? 35 : 49) }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Album(player: p, size: artSize)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(p.title).font(.system(size: dense ? 12 : 14, weight: .bold))
                        if !p.lyrics.isEmpty {
                            Text("L").font(.system(size: 9, weight: .bold)).foregroundStyle(.black).frame(
                                width: 13, height: 13
                            ).background(.white, in: RoundedRectangle(cornerRadius: 3))
                        }
                    }
                    Text(p.artist).font(.system(size: dense ? 11 : 13, weight: .medium)).foregroundStyle(
                        .white.opacity(0.60))
                }.lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                if width > 180 { Wave(playing: p.active) }
            }.frame(height: compact ? 42 : 50).contentShape(Rectangle()).onTapGesture { s.route(.music) }
            Spacer(minLength: 1)
            Scrubber(player: p)
            Spacer(minLength: 1)
            HStack(spacing: 0) {
                if !dense {
                    Glyph("list.bullet", "Playing next", color: .white.opacity(0.61), size: 32) {
                        p.showQueue = true
                        s.route(.music)
                    }.frame(maxWidth: .infinity)
                }
                transport("backward.fill", "Previous", compact ? 18 : (dense ? 17 : 21)) { p.skip(-1) }
                transport(
                    p.active ? "pause.fill" : "play.fill", "Play or pause", compact ? 21 : (dense ? 20 : 24)
                ) {
                    p.toggle()
                }
                transport("forward.fill", "Next", compact ? 18 : (dense ? 17 : 21)) { p.skip(1) }
                if !dense {
                    Glyph("laptopcomputer", "Audio output", color: .white.opacity(0.61), size: 34) {
                        s.route(.audio)
                    }.frame(maxWidth: .infinity)
                }
            }.frame(height: 32)
        }.frame(width: width, height: compact ? 100 : 112)
    }
    func transport(_ symbol: String, _ hint: String, _ size: CGFloat, action: @escaping () -> Void)
        -> some View
    {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size, weight: .bold)).foregroundStyle(
                .white.opacity(0.93)
            )
            .frame(maxWidth: .infinity, minHeight: 31).contentShape(Rectangle())
        }.buttonStyle(Press()).help(hint)
    }
}

struct MinuteRule: View {
    @ObservedObject var timer: FocusTimer
    var accent: Color
    @LocalState var start: Int?
    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let step = max(5, width / 27)
            let mark = CGFloat(timer.length / 60)
            Canvas { ctx, size in
                let mid = size.width / 2
                for delta in -16...16 {
                    let minute = Int(mark) + delta
                    if minute < 1 || minute > 120 { continue }
                    let x = mid + CGFloat(delta) * step
                    let opacity = max(0, 1.0 - pow(abs(CGFloat(delta)) / 15, 1.5))
                    if minute % 5 == 0 {
                        let number = Text(String(minute)).font(
                            .system(size: 10.5, weight: .semibold, design: .rounded)
                        ).foregroundStyle(delta == 0 ? Color.white : accent.opacity(opacity))
                        ctx.draw(number, at: .init(x: x, y: 7))
                    }
                    let color: Color =
                        delta == 0 ? .white : accent.opacity(opacity * (delta < 0 ? 0.91 : 0.43))
                    ctx.fill(
                        Path(
                            roundedRect: .init(x: x - 1.1, y: 16, width: 2.2, height: 16), cornerRadius: 1.1),
                        with: .color(color))
                }
                var pointer = Path()
                pointer.move(to: .init(x: mid, y: 35))
                pointer.addLine(to: .init(x: mid - 4, y: 41))
                pointer.addLine(to: .init(x: mid + 4, y: 41))
                pointer.closeSubpath()
                ctx.fill(pointer, with: .color(accent))
            }.contentShape(Rectangle()).gesture(
                DragGesture(minimumDistance: 1).onChanged { v in
                    guard !timer.running else { return }
                    if start == nil { start = timer.length / 60 }
                    let next = max(1, min(120, (start ?? 25) - Int((v.translation.width / step).rounded())))
                    if next != timer.length / 60 { timer.reset(next, rest: timer.resting) }
                }.onEnded { _ in start = nil }
            ).help("Drag to set minutes")
        }.frame(height: 42)
    }
}
struct FocusStrip: View {
    @EnvironmentObject var s: Store
    @ObservedObject var t: FocusTimer
    var width: CGFloat
    var accent: Color { t.resting ? Color.sea : Color(red: 1, green: 0.62, blue: 0.02) }
    func mode(_ text: String, _ rest: Bool) -> some View {
        Button {
            t.reset(rest ? s.prefs.breakMinutes : s.prefs.focusMinutes, rest: rest)
        } label: {
            Text(text).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(
                t.resting == rest ? .white : .white.opacity(0.64)
            )
            .frame(height: 23).padding(.horizontal, 10).background(
                t.resting == rest ? accent.opacity(0.51) : Color.white.opacity(0.13), in: Capsule())
        }
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                mode("Focus", false)
                Spacer(minLength: 0)
                mode("Break", true)
            }
            Spacer(minLength: 3)
            MinuteRule(timer: t, accent: accent)
            Spacer(minLength: 4)
            HStack(spacing: width < 170 ? 3 : 6) {
                if width >= 300 {
                    Pill(
                        t.running ? "Pause" : "Start Timer", t.running ? "pause.fill" : "play.fill",
                        tint: accent
                    ) { t.toggle() }
                } else {
                    Glyph(
                        t.running ? "pause.fill" : "play.fill", "Start or pause", color: .white, size: 27,
                        bg: accent.opacity(0.52)
                    ) { t.toggle() }
                }
                if width > 145 {
                    Glyph(
                        t.chime ? "speaker.wave.2.fill" : "speaker.slash.fill", "Timer sound",
                        color: t.chime ? .white : .subtle, size: 27, bg: accent.opacity(t.chime ? 0.52 : 0.14)
                    ) { t.chime.toggle() }
                }
                Glyph(
                    "stopwatch.fill", "Reset timer", color: .white.opacity(0.76), size: 27,
                    bg: .white.opacity(0.13)
                ) { t.reset(t.resting ? s.prefs.breakMinutes : s.prefs.focusMinutes, rest: t.resting) }
                Spacer(minLength: 1)
                Button {
                    s.route(.focus)
                } label: {
                    Text(stamp(Double(t.left))).font(
                        .system(size: width < 162 ? 18 : 23, weight: .semibold, design: .rounded)
                    )
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(accent)
                }
            }
        }.frame(width: width, height: 107)
    }
}

extension Artwork {
    static var menuIcon: NSImage {
        let icon = NSImage(size: NSSize(width: 21, height: 18), flipped: true) { _ in
            let path = NSBezierPath()
            path.lineWidth = 2.2
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.move(to: .init(x: 2, y: 4))
            path.line(to: .init(x: 2, y: 14))
            path.curve(
                to: .init(x: 6, y: 14), controlPoint1: .init(x: 2, y: 17), controlPoint2: .init(x: 6, y: 17))
            path.line(to: .init(x: 6, y: 4))
            path.line(to: .init(x: 15, y: 14))
            path.curve(
                to: .init(x: 19, y: 14), controlPoint1: .init(x: 15, y: 17),
                controlPoint2: .init(x: 19, y: 17))
            path.line(to: .init(x: 19, y: 4))
            path.move(to: .init(x: 15, y: 4))
            path.line(to: .init(x: 6, y: 14))
            NSColor.black.setStroke()
            path.stroke()
            return true
        }
        icon.accessibilityDescription = "Mac Knotch Command Center"
        return icon
    }
}

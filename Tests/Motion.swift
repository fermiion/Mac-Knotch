import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

// Deterministic motion study. Sample the same spring constants and shelf views at 50 Hz.
// This is an offline preview and does not measure display refresh or input latency.
struct MotionSample {
    let time: Double
    var page: Page { time < 4.1 ? .home : .tray }
    var previous: Page? { page == .home ? nil : .home }
    var queue: Bool { time >= 1.52 && time < 4.55 }
    var reveal: Double {
        Spring(response: 0.34, dampingRatio: 0.90).value(
            fromValue: 0.0, toValue: 1.0, initialVelocity: 0, time: max(0, time - 1.52))
    }
    // Sample the idle hover at default speed, including the independent
    // shelf fade and the delayed appearance of the controls.
    func fade(inAt start: Double, over duration: Double, outOver exit: Double) -> Double {
        let enter = min(1, max(0, (time - start) / duration))
        let leave = min(1, max(0, (time - 6.90) / exit))
        return UnitCurve.easeOut.value(at: enter) * (1 - UnitCurve.easeIn.value(at: leave))
    }
    var progress: Double {
        let closing = time >= 6.90
        let motion = ShelfMotion(opening: !closing)
        let spring = Spring(response: motion.response, dampingRatio: motion.damping)
        return spring.value(
            fromValue: closing ? 1.0 : 0.0, toValue: closing ? 0.0 : 1.0, initialVelocity: 0,
            time: max(0, time - (closing ? 6.90 : 0.45)))
    }
    var tileProgress: Double {
        if time < 6.90 {
            return 1 - UnitCurve.easeIn.value(at: min(1, max(0, (time - 0.45) / 0.11)))
        }
        return Spring(response: ShelfMotion.splitResponse, dampingRatio: ShelfMotion.splitDamping)
            .value(fromValue: 0.0, toValue: 1.0, initialVelocity: 0,
                time: max(0, time - 6.90 - ShelfMotion.splitDelay))
    }
    var swap: Double {
        guard page != .home else { return 1 }
        return Spring(response: 0.26, dampingRatio: 0.88).value(
            fromValue: 0.0, toValue: 1.0, initialVelocity: 0,
            time: max(0, time - 4.10))
    }
}
extension IslandView {
    func preview(_ v: MotionSample) -> some View {
        let fraction = v.progress
        let alpha = v.fade(inAt: 0.45 + ShelfMotion.revealDelay, over: ShelfMotion.revealDuration,
            outOver: ShelfMotion.dismissDuration)
        let compact = compactSize
        let idleAlpha = v.time < 6.90 ? 1 - v.fade(inAt: 0.45, over: 0.07, outOver: 0.07)
            : UnitCurve.easeOut.value(at: min(1, max(0, (v.time - 7.07) / 0.10)))
        let prev = v.previous ?? v.page
        let width = pageWidth(prev) + (pageWidth(v.page) - pageWidth(prev)) * v.swap
        let base = model.bar + 114
        let height = v.queue && v.page == .home
            ? base + (pageHeight(.home) - base) * v.reveal
            : pageHeight(prev) + (pageHeight(v.page) - pageHeight(prev)) * v.swap
        let w = ShelfMotion.bounded(compact.width + (width - compact.width) * fraction,
            compact: min(model.idleTarget.width, compact.width))
        let h = max(model.cutoutSize.height,
            ShelfMotion.bounded(compact.height + (height - compact.height) * fraction, compact: compact.height))
        return ZStack(alignment: .top) {
            shape.fill(.black).frame(width: model.idleTarget.width, height: model.idleTarget.height)
            if let item = activity.tile, v.tileProgress > 0 {
                activityTile(item)
                    .scaleEffect(0.55 + 0.45 * v.tileProgress)
                    .offset(x: activity.tileRect.midX + (1 - v.tileProgress) * activity.tileSide,
                        y: activity.tileRect.minY)
                    .opacity(min(1, v.tileProgress))
            }
            ZStack(alignment: .top) {
                Glass(solid: fraction < 0.04)
                if idleAlpha > 0 { idle.frame(height: model.bar).offset(y: 9 * fraction).opacity(idleAlpha) }
                if alpha > 0.001 {
                    ZStack(alignment: .top) {
                        if let former = v.previous, v.swap < 0.999 {
                            pageContent(former).opacity(max(0, 1 - v.swap))
                        }
                        pageContent(v.page).opacity(min(1, v.swap)).scaleEffect(
                            0.96 + 0.04 * v.swap, anchor: .top)
                    }.opacity(alpha).modifier(ShelfContentBounce(animatableData: fraction))
                }
            }.frame(width: w, height: h, alignment: .top).clipShape(shape)
                .overlay(shape.stroke(.white.opacity(0.10), lineWidth: 0.8))
                .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
            if alpha > 0.001 {
                dock.opacity(alpha).scaleEffect(0.64 + 0.36 * fraction).offset(y: h + model.dockGap)
            }
        }.frame(width: 704, height: 336, alignment: .top).background(KnotchBackdrop()).knotchStyle()
    }
}

struct SampleCover: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [.indigo, .pink, .orange, .yellow], startPoint: .top, endPoint: .bottom)
            Circle().fill(Color(red: 1, green: 0.92, blue: 0.70)).frame(width: 114, height: 114).offset(
                x: 36, y: 24)
            ForEach(0..<4, id: \.self) { i in
                let tone = [Color.purple, Color.indigo, Color(red: 0.12, green: 0.07, blue: 0.31), .black][i]
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 200))
                    for k in 0...64 {
                        let y =
                            166.0 + Double(i) * 22 + sin(Double(k) * 0.10 + Double(i) * 3.5) * 32 + sin(
                                Double(k) * 0.46) * 3
                        path.addLine(to: CGPoint(x: Double(k) * 5, y: y))
                    }
                    path.addLine(to: CGPoint(x: 320, y: 320))
                    path.addLine(to: CGPoint(x: 0, y: 320))
                    path.closeSubpath()
                }.fill(tone)
            }
        }.frame(width: 320, height: 320)
    }
}
private final class PreviewWindow: NSWindow {
    var resolution: CGFloat = 2
    override var backingScaleFactor: CGFloat { resolution }
}

@MainActor func exportMotion(_ out: URL, _ s: Store) throws {
    let gif = out.appendingPathComponent("Mac Knotch Motion.gif")
    s.prefs.applyHomePreset([.music])
    s.timer.end = Date().addingTimeInterval(1500)
    s.timer.left = 1500
    s.player.source = "Local"
    s.player.application = "Local audio"
    s.player.tracks = ["Harbour Lights", "Daybreak", "Low Tide"].map {
        URL(fileURLWithPath: "/tmp/" + $0 + ".m4a")
    }
    let items = [
        s.clips[1], Entry(kind: .file, value: "/tmp/Brief.pdf"), Entry.text("#FFAB64"),
        Entry.text("https://apple.com/"), Entry(kind: .file, value: "/tmp/Demo.wav"),
        Entry.text("#68C8BA"), Entry.text("Set list"), Entry.text("https://swift.org/"),
        Entry.text("#6897F1"), Entry(kind: .file, value: "/tmp/Edits.zip"), Entry.text("Credits")
    ]
    for item in items { _ = EntryPreview.get(item) }
    s.change(s.main) { $0.items = items }

    func capture<V: View>(_ view: V, scale: CGFloat, name: String? = nil) throws -> CGImage {
        let host = NSHostingView(rootView: view.environment(\.displayScale, scale))
        let size = host.fittingSize
        let window = PreviewWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless,
                                   backing: .buffered, defer: false)
        window.resolution = scale
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale),
            pixelsHigh: Int(size.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { throw KnotchError.message("Could not render frame") }
        rep.size = size
        host.cacheDisplay(in: host.bounds, to: rep)
        guard let image = rep.cgImage else { throw KnotchError.message("Empty frame") }
        if let name {
            try rep.representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(name + ".png"))
        }
        return image
    }
    for (tab, name) in [(SectionName.overview, "live-activities"), (.shelf, "widget-gallery")] {
        _ = try capture(SettingsView(tab: tab).environmentObject(s)
            .frame(width: 888, height: 650).surface(), scale: 2, name: name)
    }
    let hold: [Int: Int] = [0: 22, 69: 7, 102: 73, 227: 78, 405: 10]
    var frames = [0]
    for (a, b) in [(23, 69), (76, 102), (205, 227), (345, 405)] { frames += Array(a...b) }
    guard
        let dest = CGImageDestinationCreateWithURL(
            gif as CFURL, UTType.gif.identifier as CFString, frames.count, nil)
    else { throw KnotchError.message("GIF creation failed") }
    CGImageDestinationSetProperties(
        dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
    for frame in frames {
        try autoreleasepool {
            let sample = MotionSample(time: Double(frame) / 50)
            let m = IslandState()
            m.cutoutSize = CGSize(width: 164, height: 32)
            m.page = sample.page
            m.expanded = true
            m.upNext = sample.queue
            let view = IslandView(model: m, p: s.player, timer: s.timer, sys: s.system, sample: sample)
                .environmentObject(s)
            if let name = [50: "now-playing", 102: "up-next", 227: "file-tray"][frame] {
                _ = try capture(view, scale: 3, name: name)
            }
            let image = try capture(view, scale: 2)
            let delay = Double(hold[frame] ?? 1) / 50
            CGImageDestinationAddImage(
                dest, image,
                [
                    kCGImagePropertyGIFDictionary: [
                        kCGImagePropertyGIFDelayTime: delay, kCGImagePropertyGIFUnclampedDelayTime: delay,
                    ]
                ] as CFDictionary)
        }
    }
    guard CGImageDestinationFinalize(dest) else { throw KnotchError.message("Could not finish GIF") }
}

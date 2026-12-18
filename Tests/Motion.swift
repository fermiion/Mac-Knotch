import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

// Deterministic motion study. Sample the same spring constants and shelf views at 50 Hz.
// This is an offline preview and does not measure display refresh or input latency.
struct MotionSample {
    let time: Double
    var page: Page { time < 1.74 ? .home : time < 3.06 ? .tray : time < 4.30 ? .widgets : .clipboard }
    var previous: Page? { page == .home ? nil : page == .tray ? .home : page == .widgets ? .tray : .widgets }
    // Sample the idle hover at default speed, including the independent
    // shelf fade and the delayed appearance of the controls.
    func fade(inAt start: Double, over duration: Double, outOver exit: Double) -> Double {
        let enter = min(1, max(0, (time - start) / duration))
        let leave = min(1, max(0, (time - 5.64) / exit))
        return UnitCurve.easeOut.value(at: enter) * (1 - UnitCurve.easeIn.value(at: leave))
    }
    var progress: Double {
        let spring = Spring(response: 0.34, dampingRatio: 0.90)
        let closing = time >= 5.64
        return spring.value(
            fromValue: closing ? 1.0 : 0.0, toValue: closing ? 0.0 : 1.0, initialVelocity: 0,
            time: max(0, time - (closing ? 5.64 : 0.45)))
    }
    var swap: Double {
        guard page != .home else { return 1 }
        return Spring(response: 0.26, dampingRatio: 0.88).value(
            fromValue: 0.0, toValue: 1.0, initialVelocity: 0,
            time: max(0, time - (page == .tray ? 1.74 : page == .widgets ? 3.06 : 4.30)))
    }
}
extension IslandView {
    func preview(_ v: MotionSample) -> some View {
        let fraction = v.progress
        let alpha = v.fade(inAt: 0.55, over: 0.15, outOver: 0.07)
        let controls = v.fade(inAt: 0.55, over: 0.15, outOver: 0.06)
        let visibility = v.fade(inAt: 0.45, over: 0.09, outOver: 0.24)
        let prev = v.previous ?? v.page
        let width = pageWidth(prev) + (pageWidth(v.page) - pageWidth(prev)) * v.swap
        let height = pageHeight(prev) + (pageHeight(v.page) - pageHeight(prev)) * v.swap
        let w = model.idleTarget.width + (width - model.idleTarget.width) * fraction
        let h = model.idleTarget.height + (height - model.idleTarget.height) * fraction
        return ZStack(alignment: .top) {
            // The physical camera cutout remains when the shelf is invisible.
            shape.fill(.black).frame(width: model.idleTarget.width, height: model.idleTarget.height)
            ZStack(alignment: .top) {
                Glass(solid: fraction < 0.04)
                if alpha > 0.001 {
                    ZStack(alignment: .top) {
                        if let former = v.previous, v.swap < 0.999 {
                            pageContent(former).opacity(max(0, 1 - v.swap))
                        }
                        pageContent(v.page).opacity(min(1, v.swap)).scaleEffect(
                            0.96 + 0.04 * v.swap, anchor: .top)
                    }.opacity(alpha).scaleEffect(0.97 + 0.03 * alpha, anchor: .top)
                }
            }.frame(width: w, height: h, alignment: .top).clipShape(shape)
                .overlay(shape.stroke(.white.opacity(0.10), lineWidth: 0.8))
                .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
                .opacity(visibility)
            if controls > 0.001 {
                dock.opacity(controls).scaleEffect(0.94 + 0.06 * controls).offset(y: h + model.dockGap)
            }
        }.frame(width: 882, height: 336, alignment: .top).background(KnotchBackdrop()).knotchStyle()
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
@MainActor func exportMotion(_ out: URL, _ s: Store) throws {
    let gif = out.appendingPathComponent("Mac Knotch Motion.gif")
    let hold: [Int: Int] = [0: 21, 54: 30, 108: 42, 175: 40, 237: 45, 310: 12]
    var frames = [0]
    for (a, b) in [(23, 54), (87, 108), (153, 175), (215, 237), (282, 310)] { frames += Array(a...b) }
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
            let view = IslandView(model: m, p: s.player, timer: s.timer, sys: s.system, sample: sample)
                .environmentObject(s)
            let host = NSHostingView(rootView: view)
            host.frame = CGRect(origin: .zero, size: host.fittingSize)
            host.layoutSubtreeIfNeeded()
            guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
                throw KnotchError.message("Could not render frame")
            }
            host.cacheDisplay(in: host.bounds, to: rep)
            guard let image = rep.cgImage else { throw KnotchError.message("Empty frame") }
            let delay = Double(hold[frame] ?? 1) / 50
            CGImageDestinationAddImage(
                dest, image,
                [
                    kCGImagePropertyGIFDictionary: [
                        kCGImagePropertyGIFDelayTime: delay, kCGImagePropertyGIFUnclampedDelayTime: delay,
                    ]
                ] as CFDictionary)
            if [0, 26, 32, 54, 108, 175, 237, 287, 310].contains(frame) {
                try rep.representation(using: .png, properties: [:])!.write(
                    to: out.appendingPathComponent("Motion-\(frame).png"))
            }
        }
    }
    guard CGImageDestinationFinalize(dest) else { throw KnotchError.message("Could not finish GIF") }
}

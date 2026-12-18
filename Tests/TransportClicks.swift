import AppKit
import SwiftUI

/// Send mouse events to the compact player without controlling real media.
@MainActor func transportClickCheck(_ store: Store) {
    let app = NSApplication.shared
    let player = store.player
    var commands: [[String]] = []
    player.feed.commandFixture = { args, done in
        commands.append(args)
        done(true)
    }
    let panel = Panel(size: CGSize(width: 315, height: 100), tool: nil)
    let view = MediaStrip(p: player, width: 315, compact: true).environmentObject(store).knotchStyle().environment(\.shelfControls, true).background(Color.black)
    let host = panel.install(view)
    panel.orderFrontRegardless()
    host.layoutSubtreeIfNeeded()
    let points = [CGPoint(x: 132, y: 4), CGPoint(x: 157, y: 16), CGPoint(x: 182, y: 28)]
    func click(_ point: CGPoint) {
        func event(_ type: NSEvent.EventType) -> NSEvent {
            NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
        }
        let up = event(.leftMouseUp)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            if let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                host.cacheDisplay(in: host.bounds, to: rep)
                let x = rep.pixelsWide * 140 / 315
                let y = rep.pixelsHigh * 16 / 100
                guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB), color.redComponent < 0.06 else {
                    print("FAIL · Unexpected light background on pressed transport")
                    exit(1)
                }
            } else { exit(1) }
            panel.sendEvent(up)
        }
        panel.sendEvent(event(.leftMouseDown))
    }
    for (idx, point) in points.enumerated() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6 + 0.4 * Double(idx)) {
            player.apply(PlaybackSample.decode(["title": "Click test", "playing": idx == 1])!)
            click(point)
        }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 2.3) {
        panel.orderOut(nil)
        guard commands.compactMap({ $0.last }) == ["0", "1", "0"] else {
            print("FAIL · Unexpected playback commands", commands)
            exit(1)
        }
        print("PASS · Compact player accepts both edge clicks and center click exactly once")
        exit(0)
    }
    DispatchQueue.global().asyncAfter(deadline: .now() + 5) { exit(3) }
    app.run()
}

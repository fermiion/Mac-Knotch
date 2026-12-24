import AppKit
import SwiftUI

/// Exercise full-width actions with real panel events. The routes are recorded
/// here so the test cannot actually quit the user's app or open other tools.
@MainActor func panelInteractionCheck(_ store: Store) {
    var invoked: [String] = []
    store.route = { invoked.append($0.rawValue) }
    store.closePanel = { invoked.append("Close " + $0.rawValue) }
    store.prefs.tiles = [.focus, .calendar, .notes, .clock, .files, .stats, .awake, .calc]
    let panel = Panel(size: Tool.center.panelSize(8), tool: .center)
    let view = CommandView(player: store.player, timer: store.timer, sys: store.system,
                           quit: { invoked.append("Quit") })
        .environmentObject(store).knotchStyle()
    let host = panel.install(view)
    panel.makeKeyAndOrderFront(nil)
    host.layoutSubtreeIfNeeded()
    func click(_ x: CGFloat, _ y: CGFloat, in target: Panel? = nil) async {
        let panel = target ?? panel
        func mouse(_ type: NSEvent.EventType) -> NSEvent {
            NSEvent.mouseEvent(with: type, location: CGPoint(x: x, y: y), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
        }
        panel.sendEvent(mouse(.leftMouseDown))
        try? await Task.sleep(for: .milliseconds(75))
        panel.sendEvent(mouse(.leftMouseUp))
        // Let the previous event finish even during a slow render.
        try? await Task.sleep(for: .milliseconds(250))
    }

    // Simulate denial followed by a grant while the shelf stays open. Never
    // prompt the test runner or read a real browser window.
    let shelf = Panel(size: CGSize(width: 316, height: 109), tool: nil)
    let player = Player()
    let bundle = "com.apple.Safari.WebApp.fixture"
    player.apply(PlaybackSample(bundle: bundle, title: "Present", artist: "Artist", playing: true,
                                duration: 123, elapsed: 2, measured: Date()))
    player.application = "YouTube"
    var access = false
    var requests: [String] = []
    var reloaded = false
    let queue = UpNext(player: player, readQueue: { _ in
        guard access else { return [] }
        reloaded = true
        return [.init(title: "Next", artist: "", current: false)]
    }, hasAccess: { _ in access }, requestAccess: { requests.append($0) })
        .environmentObject(store).environment(\.shelfControls, true).knotchStyle()
    let queueHost = shelf.install(queue)
    shelf.setFrameOrigin(CGPoint(x: 400, y: 20))
    shelf.orderFrontRegardless()
    queueHost.layoutSubtreeIfNeeded()
    final class Device {
        var writes: [Double] = []
        var wroteOnMain = false
    }
    let device = Device()
    let output = VolumeControl(write: {
        device.wroteOnMain = device.wroteOnMain || Thread.isMainThread
        device.writes.append($0)
        Thread.sleep(forTimeInterval: 0.015)
    }, read: { (device.writes.last ?? 0, false) })
    output.value = 0
    for i in 1...500 { output.set(Double(i) / 500) }
    precondition(output.value == 1)
    Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(500))
        for (i, y) in [182, 149, 116, 73].enumerated() {
            await click(27, 27)
            await click(i.isMultiple(of: 2) ? 212 : 36, CGFloat(y))
        }
        for i in 0..<8 {
            await click(CGFloat(46 + (i % 4) * 83), CGFloat(186 - (i / 4) * 81))
        }
        await click(315, 27)
        await click(54, 260)
        await click(288, 260)
        await click(24, 30, in: shelf)
        try? await Task.sleep(for: .milliseconds(300))
        await click(286, 30, in: shelf)
        access = true
        try? await Task.sleep(for: .milliseconds(1700))
        panel.orderOut(nil)
        shelf.orderOut(nil)
        guard store.prefs.youtubePlaylist == true, requests == [bundle, bundle], reloaded else {
            print("FAIL · YouTube opt-in, Settings action or grant refresh", requests, reloaded)
            exit(1)
        }
        print("PASS · Nonactivating shelf accepts YouTube opt-in and Settings clicks and reloads on grant")
        let expected = [Tool.launcher.rawValue, Tool.audio.rawValue, "Close " + Tool.center.rawValue, "Quit"]
            + store.prefs.tiles.map(\.rawValue) + [Tool.settings.rawValue, Tool.music.rawValue, Tool.audio.rawValue]
        guard invoked == expected, store.player.showQueue else {
            print("FAIL · Command Center actions", invoked)
            exit(1)
        }
        print("PASS · Command Center menu, eight tiles, Settings, queue and output each handle a single click")
        let model = IslandState()
        store.player.active = true
        store.timer.end = Date().addingTimeInterval(120)
        var selected: [Page] = []
        model.openAction = { selected.append($0) }
        let size = CGSize(width: model.width + 48, height: model.windowHeight)
        let livePanel = Panel(size: size, tool: nil)
        var heights: [CGFloat] = []
        var scales: [CGFloat] = []
        let live = IslandView(model: model, p: store.player, timer: store.timer, sys: store.system,
            measureContent: { scales.append($0) }, measureShelf: { size, _ in heights.append(size.height) }).environmentObject(store)
        let liveHost = livePanel.install(live)
        livePanel.setFrameOrigin(CGPoint(x: 50, y: 40))
        livePanel.orderFrontRegardless()
        liveHost.layoutSubtreeIfNeeded()
        let rect = ActivityLayout(store, model: model).tileRect
        await click(size.width / 2 + rect.midX, size.height - rect.midY, in: livePanel)
        if !store.reduce {
            model.expanded = true
            try? await Task.sleep(for: .milliseconds(900))
            let target = model.height(for: .home, compact: store.prefs.playerOnly)
            guard heights.contains(where: { $0 > target + 3 }) else {
                print("FAIL · Live shelf did not overshoot", heights); exit(1)
            }
            guard scales.contains(where: { $0 > 1.055 }), abs((scales.last ?? 0) - 1) < 0.01 else {
                print("FAIL · Content did not bounce with the shelf", scales); exit(1)
            }
            scales.removeAll()
            heights.removeAll()
            model.expanded = false
            try? await Task.sleep(for: .milliseconds(900))
            guard heights.contains(where: { $0 < model.bar - 1 }),
                abs((heights.last ?? 0) - model.bar) < 1 else {
                print("FAIL · Live shelf did not rebound", heights); exit(1)
            }
            guard scales.contains(where: { $0 > 0.55 && $0 < 0.98 }), scales.contains(where: { $0 < 0.46 }) else {
                print("FAIL · Content did not follow closing spring", scales); exit(1)
            }
            print("PASS · Shelf contents follow opening and closing springs")
            print("PASS · Live shelf overshoots and returns to compact height")
        }
        livePanel.orderOut(nil)
        guard selected == [.home] else { print("FAIL · Album tile click", selected); exit(1) }
        print("PASS · Left activity square opens Now Playing exactly once")
        guard !device.wroteOnMain, device.writes.count <= 2, device.writes.last == 1, output.value == 1 else {
            print("FAIL · Volume coalescing or final level", device.writes)
            exit(1)
        }
        print("PASS · 500 volume inputs preserve the final level without blocking the UI or queuing stale writes")
        exit(0)
    }
    DispatchQueue.global().asyncAfter(deadline: .now() + 25) { exit(3) }
    NSApplication.shared.run()
}

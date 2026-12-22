import AVFoundation
import AppKit
import SwiftUI
import UniformTypeIdentifiers

#if !VERIFY
    @main
    struct MacKnotch {
        @MainActor static func main() {
            if CommandLine.arguments.dropFirst().first == "--check" {
                var tray = Tray()
                let entry = Entry.text("Sample")
                tray.insert([entry, entry])
                let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
                guard tray.items.count == 1, Calculate.result("2+3*4") == "14",
                    Bundle.main.bundleIdentifier == "local.macknotch.desktop",
                    Bundle.main.object(forInfoDictionaryKey: "LSUIElement") as? Bool == false,
                    Bundle.main.object(forInfoDictionaryKey: "LSBackgroundOnly") as? Bool == false,
                    Bundle.main.object(forInfoDictionaryKey: "CFBundlePackageType") as? String == "APPL",
                    Bundle.main.object(forInfoDictionaryKey: "LSApplicationCategoryType") as? String
                        == "public.app-category.utilities",
                    Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
                        == "Mac Knotch",
                    Bundle.main.url(forResource: "mediaremote-adapter", withExtension: "pl") != nil,
                    FileManager.default.isExecutableFile(
                        atPath: Bundle.main.bundleURL.appendingPathComponent(
                            "Contents/Frameworks/MediaRemoteAdapter.framework/MediaRemoteAdapter"
                        ).path),
                    Bundle.main.url(forResource: "MacKnotch", withExtension: "icns") != nil,
                    Artwork.logo != nil, Artwork.banner != nil, Artwork.idleBanner != nil,
                    let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String,
                    Data(base64Encoded: key)?.count == 32,
                    Bundle.main.object(forInfoDictionaryKey: "SUVerifyUpdateBeforeExtraction") as? Bool == true,
                    Bundle.main.object(forInfoDictionaryKey: "SURequireFeedBundleIdentifier") as? Bool == true,
                    Bundle.main.object(forInfoDictionaryKey: "SURequireSignedFeed") as? Bool == true,
                    Bundle.main.object(forInfoDictionaryKey: "SUEnableAutomaticChecks") as? Bool == true,
                    Bundle.main.object(forInfoDictionaryKey: "SUAllowsAutomaticUpdates") as? Bool == false,
                    let feed = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String,
                    URL(string: feed)?.scheme == "https",
                    let version
                else { exit(1) }
                print("Mac Knotch \(version) · bundle resources and model checks passed")
                return
            }
            let app = NSApplication.shared
            if CommandLine.arguments.dropFirst().first == "--render-check" {
                let sample = Store(
                    root: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
                let model = IslandState()
                model.expanded = true
                let island = IslandView(
                    model: model, p: sample.player, timer: sample.timer, sys: sample.system
                ).environmentObject(sample)
                let host = NSHostingView(rootView: island)
                host.frame = NSRect(origin: .zero, size: host.fittingSize)
                guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { exit(1) }
                host.cacheDisplay(in: host.bounds, to: rep)
                guard rep.pixelsWide > 600, rep.pixelsHigh >= 190 else { exit(2) }
                print(
                    "Mac Knotch · offscreen shelf passed · \(rep.pixelsWide) × \(rep.pixelsHigh) · \(NSScreen.screens.count) visible displays"
                )
                return
            }
            app.setActivationPolicy(.regular)
            let delegate = Desktop()
            app.delegate = delegate
            withExtendedLifetime(delegate) { app.run() }
        }
    }
#endif
@MainActor final class Desktop: NSObject, NSApplicationDelegate {
    let s: Store
    override convenience init() { self.init(store: .shared) }
    init(store: Store) {
        s = store
        super.init()
    }
    var mainWindow: NSWindow?
    var islands: [IslandController] = []
    var status: NSStatusItem?
    var panels: [String: Panel] = [:]
    var monitors: [Any] = []
    var jiggle = Jiggle()
    var shook = false
    var sampler: NSColorSampler?
    var transient: Set<Tool> = [.launcher, .calc, .center, .ring, .snap, .ribbon]
    var reposition: DispatchWorkItem?
    var current: NSScreen? {
        NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
    }
    var active: IslandController? { islands.first { $0.screen == current } ?? islands.first }
    private var started = false
    func applicationWillFinishLaunching(_ notification: Notification) {
        installMenu()
        // Start on the next AppKit run-loop turn even when Launch Services
        // never sends its open-application event (e.g. direct binary launch).
        DispatchQueue.main.async { [weak self] in self?.startDesktop() }
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        startDesktop()
    }
    private func startDesktop() {
        guard !started else { return }
        started = true
        #if !VERIFY
        if let menu = NSApp.mainMenu?.items.first?.submenu {
            AppUpdates.shared.start(in: menu)
        }
        #endif
        presentMain()
        AppRegistration.refreshIfInstalled()

        s.route = { [weak self] tool in self?.run(tool) }
        s.openTray = { [weak self] id in
            guard let self else { return }
            if id == self.s.main {
                self.active?.show(.tray, keep: 2.8)
            } else {
                self.show(.floating, tray: id)
            }
        }
        s.closeTray = { [weak self] id in self?.close(id.uuidString) }
        s.closePanel = { [weak self] t in self?.dismiss(t) }
        s.sizeCommandCenter = { [weak self] compact in
            guard let self, let panel = self.panels[Tool.center.rawValue] else { return }
            var rect = panel.frame
            let height = min(
                compact ? 300 : Tool.center.panelSize(self.s.prefs.tiles.count).height,
                panel.screen?.visibleFrame.height ?? 640)
            rect.origin.y = rect.maxY - height
            rect.size.height = height
            if self.s.reduce {
                panel.setFrame(rect, display: true)
            } else {
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.22 / self.s.prefs.speed
                    context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                    panel.animator().setFrame(rect, display: true)
                }
            }
        }
        s.previewActivity = { [weak self] in
            guard let self else { return }
            self.islands.forEach { $0.hide() }
            self.s.tryActivity()
        }
        s.configChanged = { [weak self] in self?.updateDisplays() }
        s.resetKeys = { [weak self] in if let self { Keys.shared.install(self.s) } }
        s.showProblem = { text in
            DispatchQueue.main.async {
                let a = NSAlert()
                a.messageText = "Mac Knotch"
                a.informativeText = text
                NSApp.activate(ignoringOtherApps: true)
                a.runModal()
            }
        }
        s.timer.reset(s.prefs.focusMinutes)
        s.timer.done = { [weak self] in
            guard let self else { return }
            let t = self.s.timer
            self.s.tell(
                t.resting ? "leaf" : "checkmark.circle.fill", t.resting ? "Break over" : "Focus complete")
            if self.s.timer.chime { NSSound(named: "Glass")?.play() }
            t.reset(t.resting ? self.s.prefs.focusMinutes : self.s.prefs.breakMinutes, rest: !t.resting)
        }
        s.player.failure = s.showProblem
        s.player.start(automatic: s.prefs.automaticMedia != false)
        NSApp.servicesProvider = self
        NotificationCenter.default.addObserver(
            self, selector: #selector(displayChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(displayChanged), name: NSWorkspace.didWakeNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(activated(_:)), name: NSWorkspace.didActivateApplicationNotification,
            object: nil)
        if let app = NSWorkspace.shared.frontmostApplication,
            app.processIdentifier != ProcessInfo.processInfo.processIdentifier
        {
            s.system.previousApp = app
        }
        updateDisplays()
        installEvents()
        s.resetKeys()
        s.system.start(s)
        s.files.watch()
        if s.prefs.savedClips { s.clipboard.persistence(true) }
        s.clipboard.monitor()
        if !s.noticeError.isEmpty { s.showProblem(s.noticeError) }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        for tool in transient { dismiss(tool) }
        presentMain(mainWindow?.isVisible == false ? .overview : nil)
        return false
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard s.screenRecorder.process != nil else { return .terminateNow }
        s.screenRecorder.finishForQuit { [weak self] finished in
            if finished { self?.s.archive.flush() }
            sender.reply(toApplicationShouldTerminate: finished)
            if !finished {
                self?.s.showProblem(
                    "The screen recording is still finishing. Stop it in the menu bar, then quit again.")
            }
        }
        return .terminateLater
    }
    func applicationWillTerminate(_ notification: Notification) {
        reposition?.cancel()
        s.player.stop()
        s.system.monitor?.invalidate()
        s.system.output.stop()
        s.clipboard.timer?.invalidate()
        s.timer.token?.invalidate()
        if let activity = s.system.activity { ProcessInfo.processInfo.endActivity(activity) }
        if let status { NSStatusBar.system.removeStatusItem(status) }
        Keys.shared.uninstall()
        if s.recording { s.system.record(s) }
        s.archive.flush()
        s.clipboard.queue.sync {}
        monitors.forEach { NSEvent.removeMonitor($0) }
        for island in islands { island.stop() }
    }
    @objc func activated(_ n: Notification) {
        s.clipboard.switchedApps()
        if let a = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
            a.processIdentifier != ProcessInfo.processInfo.processIdentifier, a.activationPolicy == .regular
        {
            s.system.previousApp = a
        }
    }
    @objc func displayChanged() {
        reposition?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.updateDisplays() }
        reposition = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }
    func installStatusIfPossible() {
        guard status == nil, !NSScreen.screens.isEmpty else { return }
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let b = status?.button {
            b.image = Artwork.menuIcon
            b.action = #selector(statusPressed)
            b.target = self
            b.sendAction(on: [.leftMouseUp, .rightMouseUp])
            b.toolTip = "Mac Knotch · Right-click for menu"
        }
    }
    func updateDisplays() {
        installStatusIfPossible()
        islands.forEach { $0.stop() }
        let screens = s.prefs.allDisplays ? NSScreen.screens : Array(NSScreen.screens.prefix(1))
        islands = screens.map { IslandController(screen: $0, store: s) }
    }
    func installEvents() {
        let mask: NSEvent.EventTypeMask = [
            .mouseMoved, .leftMouseDragged, .rightMouseDragged, .leftMouseDown, .rightMouseDown, .leftMouseUp,
            .rightMouseUp,
        ]
        if let global = NSEvent.addGlobalMonitorForEvents(
            matching: mask, handler: { [weak self] e in self?.pointer(e) })
        {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(
            matching: mask.union([.scrollWheel, .keyDown]),
            handler: { [weak self] e in
                guard let self else { return e }
                if e.type == .keyDown {
                    if NSApp.modalWindow == nil, let panel = e.window as? Panel {
                        if e.keyCode == 53 && !Keys.shared.recording {
                            panel.escape()
                            return nil
                        }
                        if e.modifierFlags.contains(.command), e.charactersIgnoringModifiers == "w" {
                            panel.escape()
                            return nil
                        }
                        if e.modifierFlags.contains(.command), e.charactersIgnoringModifiers == "," {
                            self.run(.settings)
                            return nil
                        }
                    }
                } else if e.type == .scrollWheel {
                    if let island = self.islands.first(where: { $0.panel == e.window }), island.scroll(e) {
                        return nil
                    }
                } else {
                    self.pointer(e)
                }
                return e
            })
        {
            monitors.append(local)
        }
    }
    func pointer(_ e: NSEvent) {
        let p = NSEvent.mouseLocation
        let drag = e.type == .leftMouseDragged || e.type == .rightMouseDragged
        var fileDrag = false
        if drag && (s.prefs.jiggle || islands.contains(where: { $0.contains(p) })) {
            fileDrag = NSPasteboard(name: .drag).availableType(from: Paste.types) != nil
        }
        for c in islands { c.track(p, drag: fileDrag) }
        if drag && fileDrag && s.prefs.jiggle && !shook && jiggle.accept(p, time: e.timestamp) {
            shook = true
            show(.floating, tray: s.floating, near: p)
        }
        if e.type == .leftMouseUp || e.type == .rightMouseUp {
            shook = false
            jiggle = Jiggle()
        }
        if e.type == .leftMouseDown || e.type == .rightMouseDown {
            if e.type == .leftMouseDown && e.clickCount == 1, let panel = e.window as? Panel,
                let tool = panel.tool,
                ![Tool.desk, .ring, .launcher, .calc, .ribbon, .center, .music].contains(tool)
            {
                let pt = e.locationInWindow
                let localTop = panel.frame.height - pt.y
                let left = tool == .settings ? CGFloat(410) : min(180, panel.frame.width * 0.52)
                if localTop >= 6 && localTop < 43 && pt.x > left
                    && pt.x < panel.frame.width - (tool == .settings ? 165 : 107)
                {
                    panel.performDrag(with: e)
                    return
                }
            }
            if NSApp.modalWindow != nil { return }
            let isStatus = status?.button?.window?.frame.contains(p) ?? false
            for t in transient {
                if let w = panels[t.rawValue], w.isVisible, !w.frame.contains(p), !isStatus { dismiss(t) }
            }
        }
    }
    @objc func statusPressed() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            let menu = NSMenu()
            menu.addItem(withTitle: "Open Mac Knotch", action: #selector(openMain), keyEquivalent: "")
                .target = self
            menu.addItem(.separator())
            for t in [
                Tool.center, .home, .files, .floating, .clipboard, .ribbon, .launcher, .notes, .tasks, .music,
                .record, .settings,
            ] {
                let item = menu.addItem(
                    withTitle: t == .record && s.screencasting ? "Stop Recording" : t.rawValue,
                    action: #selector(menuAction(_:)), keyEquivalent: "")
                item.representedObject = t.rawValue
                item.target = self
                item.image = NSImage(systemSymbolName: t.icon, accessibilityDescription: t.rawValue)
            }
            menu.addItem(.separator())
            menu.addItem(
                withTitle: "Quit Mac Knotch", action: #selector(NSApplication.terminate(_:)),
                keyEquivalent: "q"
            ).target = NSApp
            status?.menu = menu
            status?.button?.performClick(nil)
            status?.menu = nil
        } else if panels[Tool.center.rawValue]?.isVisible == true {
            dismiss(.center)
        } else {
            run(.center)
        }
    }
    @objc func menuAction(_ item: NSMenuItem) {
        if let name = item.representedObject as? String, let t = Tool(rawValue: name) { run(t) }
    }
    @objc func addToTray(
        _ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) { s.add(Paste.read(pasteboard), to: s.main, reveal: true) }
    @objc func addToFloating(
        _ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) { s.add(Paste.read(pasteboard), to: s.floating, reveal: true) }
    func dismiss(_ tool: Tool) {
        if tool == .settings {
            mainWindow?.performClose(nil)
            return
        }
        let keys = panels.compactMap { $0.value.tool == tool ? $0.key : nil }
        for key in keys { close(key) }
    }
    func close(_ key: String) {
        guard let p = panels.removeValue(forKey: key) else { return }
        p.orderOut(nil)
        p.contentView = nil
        p.close()
    }
    func run(_ tool: Tool) {
        for other in transient where other != tool { dismiss(other) }
        switch tool {
        case .settings:
            presentMain(s.editShelf ? .shelf : .general)
        case .home, .files, .widgets:
            let page: Page = tool == .home ? s.prefs.startPage : tool == .files ? .tray : .widgets
            active?.show(page, keep: 3.5)
        case .add: s.files.choose(s.main)
        case .floating: show(tool, tray: s.floating)
        case .newTray: s.newTray()
        case .record:
            islands.forEach { $0.hide() }
            s.screenRecorder.toggle(s)
        case .memo: s.system.record(s)
        case .awake: s.system.toggleAwake(s)
        case .capture, .ocr:
            islands.forEach { $0.hide() }
            s.files.capture(text: tool == .ocr)
        case .pick:
            sampler = NSColorSampler()
            sampler?.show { [weak self] color in
                Task { @MainActor in
                    if let c = color?.usingColorSpace(.sRGB) {
                        let text = String(
                            format: "#%02X%02X%02X", Int((c.redComponent * 255).rounded()),
                            Int((c.greenComponent * 255).rounded()), Int((c.blueComponent * 255).rounded()))
                        self?.s.copyText(text)
                        self?.s.tell("eyedropper", text)
                    }
                    self?.sampler = nil
                }
            }
        case .emoji:
            if let previous = s.system.previousApp { previous.activate() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { NSApp.orderFrontCharacterPalette(nil) }
        case .camera:
            Task {
                if await AVCaptureDevice.requestAccess(for: .video)
                    && AVCaptureDevice.default(for: .video) != nil
                {
                    show(.camera)
                } else {
                    s.showProblem("Check the camera connection and Camera access in System Settings.")
                }
            }
        case .ring: show(.ring, near: NSEvent.mouseLocation)
        default: show(tool)
        }
    }
    func show(_ tool: Tool, tray: UUID? = nil, near: CGPoint? = nil) {
        guard let screen = current else { return }
        let key = tray?.uuidString ?? tool.rawValue
        var size = tool == .desk ? screen.frame.size : tool.panelSize(s.prefs.tiles.count)
        if tool == .ribbon {
            size.width = max(620, screen.visibleFrame.width - 32)
            size.height = min(320, max(205, size.width / 6 + 45))
        }
        if tool != .desk {
            size.width = min(size.width, screen.visibleFrame.width - 16)
            size.height = min(size.height, screen.visibleFrame.height - 16)
        }
        let w: Panel
        if let existing = panels[key], existing.frame.size == size {
            w = existing
            if near == nil && w.isVisible {
                w.show(activate: true, motion: !s.reduce)
                return
            }
        } else {
            close(key)
            w = Panel(size: size, tool: tool, floating: tool == .floating)
            panels[key] = w
            w.escape = { [weak self] in self?.close(key) }
            let view = PanelEntrance(tool: tool, tray: tray).environmentObject(s)
            let root = w.install(view, drop: tray != nil || tool == .music)
            root.receive = { [weak self] entries in
                guard let self else { return false }
                if let tray {
                    self.s.add(entries, to: tray)
                    return true
                }
                if tool == .music {
                    let files = entries.compactMap(\.file).filter {
                        UTType(filenameExtension: $0.pathExtension)?.conforms(to: .audio) == true
                    }
                    if !files.isEmpty {
                        self.s.player.enqueue(files)
                        return true
                    }
                }
                return false
            }
        }
        let area = screen.visibleFrame.insetBy(dx: 8, dy: 8)
        var pos = CGPoint(x: area.midX - size.width / 2, y: area.midY - size.height / 2)
        if let p = near {
            pos = CGPoint(x: p.x - size.width / 2, y: p.y - size.height / 2)
        } else if tool == .center, let rect = status?.button?.window?.frame, screen.frame.intersects(rect) {
            pos = CGPoint(x: rect.midX - size.width / 2, y: area.maxY - size.height)
        } else if tool == .floating {
            let n = CGFloat(panels.values.filter { $0.tool == .floating }.count - 1)
            pos.x += 24 * n
            pos.y -= 24 * n
        } else if tool == .launcher {
            pos.y = area.minY + (area.height - size.height) * 0.68
        }
        pos.x = max(area.minX, min(area.maxX - size.width, pos.x)).rounded()
        pos.y = max(area.minY, min(area.maxY - size.height, pos.y)).rounded()
        if tool == .ribbon { pos.y = area.minY + 16 }
        if tool == .desk { pos = screen.frame.origin }
        w.setFrameOrigin(pos)
        w.show(activate: near == nil || tool == .ring, motion: !s.reduce)
    }
}

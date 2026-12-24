import AppKit
import SwiftUI
import UniformTypeIdentifiers

extension Tool {
    func panelSize(_ count: Int = 12) -> CGSize {
        switch self {
        case .ribbon: CGSize(width: 1090, height: 228)
        case .launcher: CGSize(width: 600, height: 462)
        case .calc: CGSize(width: 480, height: 166)
        case .settings: CGSize(width: 746, height: 574)
        case .notes: CGSize(width: 675, height: 461)
        case .clipboard: CGSize(width: 586, height: 491)
        case .music: CGSize(width: 379, height: 488)
        case .floating: CGSize(width: 424, height: 342)
        case .focus: CGSize(width: 350, height: 198)
        case .center: CGSize(width: 342, height: CGFloat(218 + min(4, (count + 3) / 4) * 81))
        case .camera: CGSize(width: 446, height: 337)
        case .audio: CGSize(width: 312, height: 82)
        case .clock: CGSize(width: 410, height: 206)
        case .prompt: CGSize(width: 663, height: 382)
        case .calendar: CGSize(width: 390, height: 520)
        case .ring: CGSize(width: 285, height: 285)
        case .stats: CGSize(width: 372, height: 245)
        case .snap: CGSize(width: 384, height: 380)
        default: CGSize(width: 376, height: 421)
        }
    }
}
// The notch is a nonactivating panel. A first click should operate the control.
final class PanelHost<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class DropRoot: NSView {
    var onTarget: (Bool) -> Void = { _ in }
    var receive: (([Entry]) -> Bool)?
    init(_ view: NSView, size: CGSize, drop: Bool) {
        super.init(frame: NSRect(origin: .zero, size: size))
        view.frame = bounds
        view.autoresizingMask = [.width, .height]
        addSubview(view)
        if drop { registerForDraggedTypes(Paste.types) }
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if let v = sender.draggingSource as? NSView, v.window === window { return [] }
        guard sender.draggingPasteboard.availableType(from: Paste.types) != nil else { return [] }
        onTarget(true)
        return .copy
    }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        if let v = sender.draggingSource as? NSView, v.window === window { return [] }
        return .copy
    }
    override func draggingExited(_ sender: NSDraggingInfo?) { onTarget(false) }
    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool { receive != nil }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        defer { onTarget(false) }
        let items = Paste.read(sender.draggingPasteboard)
        return !items.isEmpty && (receive?(items) ?? false)
    }
    override func draggingEnded(_ sender: NSDraggingInfo) { onTarget(false) }
}
final class Panel: NSPanel {
    var escape: () -> Void = {}
    var island = false
    var tool: Tool?
    override var canBecomeKey: Bool { !island }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) { escape() }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
    init(size: CGSize, tool: Tool?, floating: Bool = false) {
        self.tool = tool
        self.island = tool == nil
        var style: NSWindow.StyleMask = [.borderless, .fullSizeContentView]
        if island || floating { style.insert(.nonactivatingPanel) }
        super.init(
            contentRect: NSRect(origin: .zero, size: size), styleMask: style, backing: .buffered, defer: false
        )
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hidesOnDeactivate = false
        hasShadow = !island
        animationBehavior = .none
        isMovableByWindowBackground = !island && tool != .desk
        level = island ? NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1) : .floating
        if tool == .center || tool == .ring || tool == .launcher { level = .popUpMenu }
        if tool == .desk { level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 2) }
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        acceptsMouseMovedEvents = true
        title = tool?.rawValue ?? "Mac Knotch"
    }
    func install<V: View>(_ view: V, drop: Bool = false) -> DropRoot {
        let host = PanelHost(rootView: view)
        host.sizingOptions = []
        let root = DropRoot(host, size: frame.size, drop: drop)
        contentView = root
        return root
    }
    func show(activate: Bool, motion: Bool) {
        if activate { NSApp.activate(ignoringOtherApps: true) }
        if !isVisible && motion { alphaValue = 0 }
        if activate { makeKeyAndOrderFront(nil) } else { orderFrontRegardless() }
        if motion && alphaValue < 1 {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.16
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                animator().alphaValue = 1
            }
        } else {
            alphaValue = 1
        }
    }
}
struct Jiggle {
    var last: CGPoint?
    var sign = 0
    var changes: [TimeInterval] = []
    var lastTime = 0.0
    mutating func accept(_ p: CGPoint, time: TimeInterval) -> Bool {
        if time - lastTime > 0.34 {
            last = nil
            changes = []
            sign = 0
        }
        lastTime = time
        guard let last else {
            last = p
            return false
        }
        let dx = p.x - last.x
        let dy = p.y - last.y
        guard max(abs(dx), abs(dy)) >= 13 else { return false }
        self.last = p
        let next = abs(dx) > abs(dy) ? (dx > 0 ? 1 : -1) : (dy > 0 ? 2 : -2)
        if next == -sign { changes.append(time) }
        sign = next
        changes = changes.filter { time - $0 < 0.58 }
        if changes.count >= 3 {
            changes = []
            return true
        }
        return false
    }
}
@MainActor final class IslandController {
    let s: Store
    let screen: NSScreen
    let panel: Panel
    let model = IslandState()
    var delay: DispatchWorkItem?
    var collapse: DispatchWorkItem?
    var forcedUntil = Date.distantPast
    var lastSwipe = Date.distantPast
    var inside = false
    init(screen: NSScreen, store: Store) {
        self.screen = screen
        self.s = store
        // Reserve the actual camera area, including nonstandard display scaling.
        let bar = screen.safeAreaInsets.top
        let cutout = bar > 0
        model.pill = store.prefs.shape == .pill || (store.prefs.shape == .auto && !cutout)
        model.bar = max(model.pill ? 30 : 32, bar + 1)
        if cutout, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            model.safeWidth = max(146, right.minX - left.maxX + 5)
            model.cutoutSize = CGSize(width: max(0, right.minX - left.maxX), height: bar)
        } else {
            model.safeWidth = model.pill ? 24 : 112
        }
        model.width = min(734, screen.frame.width - 50)
        let size = CGSize(width: model.width + 48, height: model.windowHeight)
        panel = Panel(size: size, tool: nil)
        panel.setFrameOrigin(
            CGPoint(x: (screen.frame.midX - size.width / 2).rounded(), y: screen.frame.maxY - size.height))
        model.openAction = { [weak self] page in self?.show(page) }
        model.closeAction = { [weak self] in self?.hide() }
        model.refreshPointer = { [weak self] in
            DispatchQueue.main.async { [weak self] in
                guard let self, !self.model.expanded else { return }
                self.track(NSEvent.mouseLocation)
            }
        }
        let content = IslandView(model: model, p: store.player, timer: store.timer, sys: store.system)
            .environmentObject(store)
        let root = panel.install(content, drop: true)
        root.onTarget = { [weak self] on in
            guard let self else { return }
            self.model.targeted = on
            if on { self.show(.tray, keep: 0.3) } else { self.track(NSEvent.mouseLocation) }
        }
        root.receive = { [weak self] entries in
            guard let self else { return false }
            self.s.add(entries, to: self.s.main)
            self.show(.tray, keep: 1.55)
            return true
        }
        panel.ignoresMouseEvents = true
        panel.orderFrontRegardless()
        track(NSEvent.mouseLocation)
    }
    func show(_ page: Page, keep: Double = 0.65) {
        delay?.cancel()
        delay = nil
        collapse?.cancel()
        collapse = nil
        forcedUntil = Date().addingTimeInterval(keep)
        model.page = page
        model.expanded = true
        track(NSEvent.mouseLocation)
    }
    func hide() {
        delay?.cancel()
        delay = nil
        collapse?.cancel()
        collapse = nil
        model.expanded = false
        model.pinned = false
        model.targeted = false
        panel.ignoresMouseEvents = !contains(NSEvent.mouseLocation)
    }
    func contains(_ p: CGPoint) -> Bool { pointerTarget(p) != nil }

    private enum PointerTarget { case shelf, companion }
    private func pointerTarget(_ p: CGPoint) -> PointerTarget? {
        let frame = screen.frame
        let depth = frame.maxY - p.y - model.top
        let x = p.x - frame.midX
        if model.expanded {
            return model.containsExpanded(x: x, depth: max(0, depth), compact: s.prefs.playerOnly)
                && p.y <= frame.maxY ? .shelf : nil
        }
        // Skip activity resolution for pointer events far from the menu bar.
        guard depth <= model.bar + model.hoverLift, p.y <= frame.maxY, abs(x) <= model.width / 2 + 24 else {
            return nil
        }
        let layout = ActivityLayout(s, model: model)
        if layout.primary == .quiet {
            return model.containsIdle(x: x, depth: frame.maxY - p.y) ? .shelf : nil
        }
        if layout.containsCompanion(x: x, depth: depth) { return .companion }
        return abs(x) <= layout.width / 2 ? .shelf : nil
    }
    func track(_ p: CGPoint, drag: Bool = false) {
        let target = pointerTarget(p)
        // A companion needs its own click without triggering the main hover timer.
        let hit = target == .shelf || (drag && target == .companion)
        // The panel stays at full size during animation. Outside the live shape it passes pointer events through.
        if panel.ignoresMouseEvents != (target == nil) { panel.ignoresMouseEvents = target == nil }
        if hit != inside {
            inside = hit
            model.over = hit
            if hit {
                collapse?.cancel()
                collapse = nil
                if !model.expanded && s.prefs.hover && !drag {
                    let task = DispatchWorkItem { [weak self] in
                        guard let self, self.inside, !self.model.expanded else { return }
                        self.show(self.s.prefs.startPage, keep: 0.25)
                    }
                    delay = task
                    DispatchQueue.main.asyncAfter(deadline: .now() + s.prefs.delay, execute: task)
                }
            } else {
                delay?.cancel()
                delay = nil
            }
        }
        if drag && hit && !model.expanded { show(.tray, keep: 0.35) }
        if !hit && model.expanded && !model.pinned && !model.targeted && collapse == nil {
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.collapse = nil
                if !self.inside && !self.model.pinned && !self.model.targeted {
                    if NSApp.modalWindow != nil || NSEvent.pressedMouseButtons != 0 {
                        self.track(NSEvent.mouseLocation)
                        return
                    }
                    self.hide()
                }
            }
            collapse = work
            DispatchQueue.main.asyncAfter(
                deadline: .now() + max(s.prefs.closeDelay, forcedUntil.timeIntervalSinceNow), execute: work)
        }
    }
    func scroll(_ event: NSEvent) -> Bool {
        guard event.momentumPhase.isEmpty, contains(NSEvent.mouseLocation) else { return false }
        let x = event.scrollingDeltaX
        let y = event.scrollingDeltaY
        // Pass the entire gesture through, including diagonal deltas. Intercepting
        // single wheel events here interrupts native scrolling and paging.
        let depth = screen.frame.maxY - NSEvent.mouseLocation.y - model.top
        if model.ownsScroll(depth: depth, compact: s.prefs.playerOnly) { return false }
        if model.expanded && model.page == .clipboard && abs(x) > abs(y) && depth > model.bar {
            return false
        }
        guard Date().timeIntervalSince(lastSwipe) > 0.42,
            max(abs(x), abs(y)) > (event.hasPreciseScrollingDeltas ? 2 : 0.2)
        else { return true }
        if abs(x) > abs(y) && model.expanded {
            model.changePage(x < 0 ? 1 : -1)
        } else if y < 0 && !model.expanded {
            show(s.prefs.startPage)
        } else if y > 0 && model.expanded {
            hide()
        } else {
            return false
        }
        lastSwipe = Date()
        return true
    }
    func stop() {
        delay?.cancel()
        collapse?.cancel()
        panel.orderOut(nil)
        panel.contentView = nil
    }
}

// Animate the contents while leaving the destination window and hit area stationary.
struct PanelEntrance: View {
    @EnvironmentObject var s: Store
    let tool: Tool
    var tray: UUID?
    @LocalState private var entered = false
    var body: some View {
        let visible = entered || s.reduce || tool == .desk
        PanelContent(tool: tool, tray: tray)
            .scaleEffect(
                visible ? 1 : tool == .ring ? 0.80 : 0.96, anchor: tool == .center ? .topTrailing : .center
            )
            .offset(y: visible ? 0 : tool == .ribbon ? 16 : tool == .center ? -6 : 5)
            .opacity(visible ? 1 : 0.35)
            .onAppear { withAnimation(s.quick) { entered = true } }
    }
}

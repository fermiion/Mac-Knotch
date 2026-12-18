import AppKit
import SwiftUI

enum Release {
    static let label = Bundle.main.object(forInfoDictionaryKey: "MacKnotchRelease") as? String ?? "V1.2.2"
    static let version =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.4.2"
    static let display = "\(label) (\(version))"
}

extension Desktop {
    @objc func openMain() { presentMain(.overview) }
    @objc func openPreferences() { presentMain(.general) }
    @objc func openShelf() { run(.home) }
    @objc func openCenter() { run(.center) }
    @objc func about() {
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationVersion: Release.label, .version: Release.version,
        ])
    }
    func presentMain(_ section: SectionName? = nil) {
        let window: NSWindow
        if let existing = mainWindow {
            window = existing
        } else {
            window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 888, height: 650),
                styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false
            )
            window.title = "Mac Knotch"
            window.appearance = NSAppearance(named: .darkAqua)
            window.backgroundColor = NSColor(white: 0.077, alpha: 1)
            window.isReleasedWhenClosed = false
            window.isRestorable = false
            window.collectionBehavior = [.moveToActiveSpace, .fullScreenPrimary]
            window.contentMinSize = NSSize(width: 760, height: 570)
            let content = SettingsView().environmentObject(s).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.ink)
                .knotchStyle()
            let host = NSHostingView(rootView: content)
            host.sizingOptions = []
            window.contentView = host
            window.center()
            window.setFrameAutosaveName("MacKnotchMainWindow")
            mainWindow = window
        }
        if let section { s.destination = section }
        if window.isMiniaturized { window.deminiaturize(nil) }
        if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(window.frame) }) { window.center() }
        NSApp.unhide(nil)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
    func installMenu() {
        let bar = NSMenu()
        func submenu(_ title: String) -> NSMenu {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            let menu = NSMenu(title: title)
            bar.addItem(item)
            item.submenu = menu
            return menu
        }
        let app = submenu("Mac Knotch")
        app.addItem(withTitle: "About Mac Knotch", action: #selector(about), keyEquivalent: "").target = self
        app.addItem(.separator())
        app.addItem(withTitle: "Settings…", action: #selector(openPreferences), keyEquivalent: ",").target =
            self
        app.addItem(.separator())
        let services = NSMenu(title: "Services")
        app.addItem(withTitle: "Services", action: nil, keyEquivalent: "").submenu = services
        NSApp.servicesMenu = services
        app.addItem(.separator())
        app.addItem(
            withTitle: "Hide Mac Knotch", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"
        ).target = NSApp
        let hide = app.addItem(
            withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h")
        hide.keyEquivalentModifierMask = [.option, .command]
        hide.target = NSApp
        app.addItem(
            withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)),
            keyEquivalent: ""
        ).target = NSApp
        app.addItem(.separator())
        app.addItem(
            withTitle: "Quit Mac Knotch", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"
        ).target = NSApp
        let file = submenu("File")
        file.addItem(withTitle: "Open Mac Knotch", action: #selector(openMain), keyEquivalent: "0").target =
            self
        file.addItem(withTitle: "Show Shelf", action: #selector(openShelf), keyEquivalent: "").target = self
        file.addItem(withTitle: "Command Center", action: #selector(openCenter), keyEquivalent: "").target =
            self
        file.addItem(.separator())
        file.addItem(
            withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let edit = submenu("Edit")
        for (title, action, key) in [
            ("Undo", "undo:", "z"), ("Redo", "redo:", "Z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
            ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a"),
        ] {
            edit.addItem(withTitle: title, action: NSSelectorFromString(action), keyEquivalent: key)
        }
        let window = submenu("Window")
        window.addItem(
            withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        window.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        window.addItem(.separator())
        window.addItem(withTitle: "Show Mac Knotch", action: #selector(openMain), keyEquivalent: "").target =
            self
        window.addItem(
            withTitle: "Bring All to Front", action: #selector(NSApplication.arrangeInFront(_:)),
            keyEquivalent: ""
        ).target = NSApp
        NSApp.windowsMenu = window
        NSApp.mainMenu = bar
    }
}

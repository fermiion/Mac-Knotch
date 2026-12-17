import AppKit

// Run as a separate process because the final assertion sends the real Quit command.
@MainActor func lifecycleCheck(_ store: Store) {
    let app = NSApplication.shared
    let desktop = Desktop(store: store)
    app.setActivationPolicy(.regular)
    app.delegate = desktop
    let producer = Process()
    let input = Pipe()
    producer.executableURL = URL(fileURLWithPath: "/bin/cat")
    producer.standardInput = input
    store.player.feed.streamFixture = producer
    store.prefs.automaticMedia = true
    func say(_ message: String) {
        FileHandle.standardOutput.write(Data((message + "\n").utf8))
    }
    let token = NotificationCenter.default.addObserver(
        forName: NSApplication.willTerminateNotification, object: app, queue: .main
    ) { _ in
        FileHandle.standardOutput.write(Data("PASS · AppKit delivered willTerminate\n".utf8))
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
        guard let window = desktop.mainWindow, window.isVisible, window.canBecomeMain, window.canBecomeKey,
            window.styleMask.contains(.closable), window.title == "Mac Knotch"
        else {
            say("FAIL · Launch window")
            exit(2)
        }
        say("PASS · Main window opened on launch")
        guard let menu = app.mainMenu,
            let quit = menu.items.first?.submenu?.items.first(where: { $0.keyEquivalent == "q" }),
            quit.target === app, quit.action == #selector(NSApplication.terminate(_:))
        else {
            say("FAIL · Quit command")
            exit(3)
        }
        say("PASS · Quit targets NSApplication")
        window.performClose(nil)
        guard !window.isVisible else {
            say("FAIL · Close")
            exit(4)
        }
        guard store.player.feed.live else {
            say("FAIL · Media listener not running")
            exit(8)
        }
        let event =
            #"{"type":"data","diff":false,"payload":{"bundleIdentifier":"com.apple.Music","title":"Fixture","playing":true,"elapsedTimeMicros":1000000,"durationMicros":58000000}}"#
        input.fileHandleForWriting.write(Data((event + "\n").utf8))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
            guard store.player.visible, store.player.title == "Fixture", store.player.progress > 1.0 else {
                say("FAIL · Playback after closing the window")
                exit(9)
            }
            say("PASS · Automatic listener processes playback while the main window is closed")
            _ = desktop.applicationShouldHandleReopen(app, hasVisibleWindows: true)
            guard window.isVisible, window === desktop.mainWindow else {
                say("FAIL · Reopen")
                exit(5)
            }
            say("PASS · Window closes and reopens without duplicates")
            let q = NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: "q",
                charactersIgnoringModifiers: "q", isARepeat: false, keyCode: 12)!
            say("Sending Command-Q")
            if !menu.performKeyEquivalent(with: q) {
                say("FAIL · App menu did not handle Command-Q")
                exit(6)
            }
        }
    }
    DispatchQueue.global().asyncAfter(deadline: .now() + 9) { exit(7) }
    withExtendedLifetime((desktop, token)) { app.run() }
}

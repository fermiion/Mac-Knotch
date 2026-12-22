import AppKit
import CryptoKit
import SwiftUI

@main struct Checks {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let tmp = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent(UUID().uuidString)
        let out = URL(fileURLWithPath: CommandLine.arguments[2])
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let s = Store(root: tmp)
        if CommandLine.arguments.contains("--panel-clicks") {
            panelInteractionCheck(s)
            return
        }
        if CommandLine.arguments.contains("--transport-clicks") {
            transportClickCheck(s)
            return
        }
        if CommandLine.arguments.contains("--lifecycle") {
            lifecycleCheck(s)
            return
        }
        s.system.charge = 82
        let m = IslandState()
        m.expanded = true
        func render<V: View>(_ name: String, _ view: V) throws {
            let root = view.environmentObject(s)
            let host = NSHostingView(rootView: root)
            host.frame = CGRect(origin: .zero, size: host.fittingSize)
            host.layoutSubtreeIfNeeded()
            guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
                throw KnotchError.message(name)
            }
            host.cacheDisplay(in: host.bounds, to: rep)
            print(name, rep.size)
            try rep.representation(using: .png, properties: [:])!.write(
                to: out.appendingPathComponent(name + ".png"))
        }
        let island = IslandView(model: m, p: s.player, timer: s.timer, sys: s.system).background(
            Color(red: 0.22, green: 0.31, blue: 0.43))
        for page in Page.allCases {
            m.page = page
            try render(page == .clipboard ? "Shelf Clipboard Empty" : page.rawValue, island)
        }
        m.expanded = false
        try render("Closed", island)
        m.pill = true
        m.safeWidth = 18
        try render("Pill", island)
        m.expanded = true
        m.page = .home
        s.prefs.home = Tool.presets[3].1
        try render("Writing", island)
        for t in [
            Tool.center, .settings, .launcher, .clipboard, .music, .floating, .calendar, .clock, .stats,
            .audio, .focus, .notes, .ring, .snap, .prompt, .qr,
        ] {
            let size = t.panelSize()
            try render(
                t.rawValue,
                PanelContent(tool: t).environmentObject(s).frame(width: size.width, height: size.height))
        }

        func expect(_ check: Bool, _ message: String) throws {
            if !check { throw KnotchError.message("Check failed: " + message) }
            print("PASS · " + message)
        }
        try verifyReliability(tmp, expect)
        try verifyCompactShelf(tmp)
        let installed = URL(fileURLWithPath: "/Applications/Mac Knotch.app")
        let personal = tmp.appendingPathComponent("Applications/Mac Knotch.app")
        let mounted = URL(fileURLWithPath: "/Volumes/Mac Knotch/Mac Knotch.app")
        func token(_ app: URL, _ build: String = "5") -> String? {
            AppRegistration.identifier(for: app, build: build, home: tmp)
        }
        try expect(
            token(installed) != nil && token(personal) != nil && token(installed) != token(personal),
            "System and user Applications locations register separately")
        try expect(
            token(installed, "4") != token(installed) && token(installed, "") == nil,
            "Updating the build triggers a fresh registration")
        try expect(
            token(mounted) == nil && token(tmp.appendingPathComponent("stage/Mac Knotch.app")) == nil
                && token(tmp.appendingPathComponent("copy-test/Mac Knotch.app")) == nil,
            "Mounted images, staging and test copies skip registration")
        var indexed = [URL]()
        let failed = AppRegistration.refresh(
            installed, register: { _ in false },
            index: {
                indexed.append($0)
                return true
            })
        try expect(
            !failed && indexed.isEmpty,
            "Unavailable Launch Services can retry without marking the app registered")
        let requested = AppRegistration.refresh(
            installed, register: { $0 == installed },
            index: {
                indexed.append($0)
                return true
            })
        try expect(
            requested && indexed == [installed], "Only the installed application is submitted for indexing")
        try expect(
            !AppRegistration.refresh(installed, register: { _ in true }, index: { _ in false }),
            "Failed indexing leaves the update eligible for another attempt")
        let oldPreferences = try JSONEncoder().encode(Preferences())
        let decodedOld = try JSONDecoder().decode(Preferences.self, from: oldPreferences)
        try expect(
            decodedOld.quickIcons == nil && decodedOld.solidGlass == nil,
            "Preferences without appearance settings load")
        let first = Entry.text("A short note")
        var second = Entry.text("https://example.org/guide")
        second.pinned = true
        let third = Entry.text("#318EFA")
        let fourth = Entry.text("import SwiftUI\nstruct Panel { }")
        try expect(
            first.kind == .text && second.kind == .link && third.kind == .color && fourth.kind == .code,
            "Entry types")
        let entries = [first, second, third, fourth]
        s.add(entries, to: s.main)
        s.add([first], to: s.main)
        try expect(
            s.tray(s.main).items.count == 4 && s.tray(s.main).items.first?.id == second.id,
            "Duplicate suppression and pin order")
        s.add(entries, to: s.floating)
        s.change(s.floating) { $0.items.removeAll { $0.id == third.id } }
        try expect(
            s.tray(s.floating).items.count == 3 && s.tray(s.main).items.count == 4, "Independent trays")
        s.newNote("Test note")
        s.prefs.shortcuts = Keys.defaults
        s.archive.flush()
        let restored = try s.archive.load()
        try expect(
            restored.notes.first?.title == "Test note" && restored.trays.first?.items == s.tray(s.main).items
                && restored.preferences.shortcuts == Keys.defaults,
            "Save and restore notes, files and shortcuts")
        let key = SymmetricKey(size: .bits256)
        let cipher = try Vault.seal(entries, key: key)
        let decoded = try Vault.open(cipher, key: key)
        try expect(
            decoded == entries && cipher.range(of: Data(first.value.utf8)) == nil,
            "Encrypted clipboard round trip")
        var damaged = cipher
        damaged[damaged.count - 1] ^= 1
        try expect((try? Vault.open(damaged, key: key)) == nil, "Modified ciphertext rejected")
        s.clipboard.record(entries, source: "Test app")
        s.clipboard.record([first], source: "Test app")
        try expect(
            s.clips.count == 4 && s.clips.first?.pinned == true && s.clips[0].matches("Test app"),
            "Clipboard deduplication and search")
        s.prefs.capacity = 25
        s.clipboard.record((0..<42).map { Entry.text(String($0)) }, source: "Test")
        try expect(
            s.clips.count == 25 && s.clips.first?.pinned == true, "Clipboard capacity and pin retention")
        try expect(
            Calculate.result("2^3^2") == "512" && Calculate.result("3*(15-12) + 10%") == "9.1"
                && Calculate.result("3 / 0") == nil && Calculate.result("1 +") == nil,
            "Calculator precedence and invalid input")
        var jiggle = Jiggle()
        let hits = [0, 35, 0, 40, 0].enumerated().map {
            jiggle.accept(CGPoint(x: $0.element, y: 4), time: Double($0.offset) / 10)
        }
        try expect(hits == [false, false, false, false, true], "Drag shake recognition")
        var simple = Jiggle()
        try expect(
            (0..<15).allSatisfy { !simple.accept(CGPoint(x: $0 * 25, y: 15), time: Double($0) * 0.05) },
            "Straight drags stay quiet")
        let lines = SongLine.parse("[00:03.10]second\n[00:01.05]first\n[ar:Unknown]")
        try expect(lines.count == 2 && lines[0].text == "first", "Timestamped lyrics")
        let t = FocusTimer()
        var fired = 0
        t.done = { fired += 1 }
        t.reset(5)
        t.toggle()
        t.tick(now: t.end!.addingTimeInterval(-10))
        try expect(t.left == 10 && t.running, "Timer uses a deadline")
        t.tick(now: t.end!.addingTimeInterval(1))
        t.tick(now: Date())
        try expect(fired == 1 && !t.running && t.completed == 1, "Timer finishes exactly once")
        let input = out.appendingPathComponent("Home.png")
        for format in [Conversion.jpeg, .png, .tiff, .pdf, .small] {
            let url = tmp.appendingPathComponent("sample-\(format.rawValue)." + format.suffix)
            try Transform.convert(input, to: format, output: url)
            let bytes = try Data(contentsOf: url)
            try expect(bytes.count > 250, "Image conversion · \(format.rawValue)")
        }
        let zip = tmp.appendingPathComponent("test.zip")
        try Transform.run("/usr/bin/ditto", ["-c", "-k", "--keepParent", input.path, zip.path])
        try Transform.run("/usr/bin/unzip", ["-t", zip.path])
        try expect(
            Transform.destination(in: tmp, name: "test.zip").lastPathComponent == "test 2.zip",
            "ZIP integrity and name collision avoidance")
        m.pill = false
        m.safeWidth = 172
        m.page = .tray
        try render("Items", island)
        try expect(TrayPages.columns == 5 && TrayPages.capacity == 10
            && [0, 1, 10, 11, 20, 21].map(TrayPages.count) == [0, 1, 1, 2, 2, 3],
            "File Tray shows five columns, two rows and no empty overflow page")
        let order = (0..<3).flatMap { TrayPages.range($0, total: 21) }
        try expect(order == Array(0..<21) && m.ownsScroll(depth: 101, compact: true)
            && !m.ownsScroll(depth: 20, compact: true), "File pages retain order and receive trackpad events")
        let saved = s.tray(s.main).items
        let extras = ["#F9B058", "Project notes", "#F17F70", "https://apple.com", "#69C6AA",
                      "Draft", "Another page"].map { Entry.text($0) }
        s.change(s.main) { $0.items = saved + extras }
        try render("Paged tray", island)
        s.change(s.main) { $0.items = saved }
        s.system.output.value = 0.62
        s.system.cpu = 0.29
        s.system.ram = 0.55
        s.prefs.applyHomePreset(Tool.presets[0].1)
        m.page = .home
        try render("Populated", island)
        try expect(Tool.audio.panelSize() == CGSize(width: 312, height: 82)
            && GlassVolumeSlider.level(at: -5, width: 196) == 0
            && GlassVolumeSlider.level(at: 98, width: 196) == 0.5
            && GlassVolumeSlider.level(at: 205, width: 196) == 1,
            "Compact audio panel and volume slider bounds")
        for t in [Tool.center, .audio, .clipboard, .floating, .focus, .ribbon, .tasks] {
            let sz = t.panelSize()
            try render(
                "Filled " + t.rawValue,
                PanelContent(tool: t).environmentObject(s).frame(width: sz.width, height: sz.height))
        }
        try render("Command actions", CommandView(player: s.player, timer: s.timer, sys: s.system, options: true)
            .frame(width: 342, height: 380).knotchStyle().background(Color.black))
        for section in SectionName.allCases {
            try render(
                "Settings " + section.rawValue,
                SettingsView(tab: section).environmentObject(s).frame(width: 746, height: 574).surface())
        }
        s.archive.flush()
        try render(
            "Desk",
            Desk(player: s.player, timer: s.timer).environmentObject(s).frame(width: 1024, height: 640))
        try expect(Set(Tool.allCases.map(\.rawValue)).count == Tool.allCases.count, "Unique tool identifiers")
        try expect(
            Tool.allCases.allSatisfy {
                NSImage(systemSymbolName: $0.icon, accessibilityDescription: nil) != nil
            }, "All tool symbols available")
        try expect(
            [Artwork.banner, Artwork.idleBanner].allSatisfy { image in
                image?.representations.contains { $0.pixelsWide == 1218 && $0.pixelsHigh == 276 } == true
            }, "Idle and live banners load at Retina resolution")
        try expect(
            Artwork.menuIcon?.isTemplate == false && Artwork.menuIcon?.size == NSSize(width: 21, height: 21)
                && Artwork.menuIcon !== Artwork.logo, "Menu bar uses a separate full-color copy of the app icon")
        try expect(
            Artwork.logo != nil
                && SectionName.allCases.allSatisfy {
                    NSImage(systemSymbolName: $0.symbol, accessibilityDescription: nil) != nil
                }, "Local application icon and built-in settings symbols are available")
        try expect(
            Page.allCases.allSatisfy {
                m.height(for: $0) + 46 + m.top <= m.windowHeight && m.span(for: $0) <= m.width
            }, "Shelf and page selector fit the panel")
        try expect(
            ClipGroup.all.includes(first) && ClipGroup.link.includes(second)
                && ClipGroup.color.includes(third) && !ClipGroup.pinned.includes(fourth), "Clipboard filters")
        let cover = ImageRenderer(content: SampleCover()).nsImage!
        let data = NSBitmapImageRep(data: cover.tiffRepresentation!)!.representation(
            using: .png, properties: [:])!
        try verifyPlayback(artwork: data, root: tmp, out: out)
        let landscape = Entry(kind: .image, value: "Afterglow", image: data)
        let thumbnail = EntryPreview.get(landscape)
        try expect(
            thumbnail != nil && thumbnail === EntryPreview.get(landscape) && landscape.image == data,
            "Cached display preview keeps the original clipboard image intact")
        var samples = [
            Entry.text("The review moved to 10:30. See you in the studio."), landscape,
            Entry.text("https://www.apple.com/music/"), Entry.text("#2025EA"), Entry.text("#FF9F42"),
            Entry.text("func greet(_ name: String) {\n    print(name)\n}"), Entry.text("#2982FF"),
        ]
        for idx in samples.indices {
            samples[idx].source =
                ["Notes", "Preview", "Safari", "Color Picker", "Color Picker", "Xcode", "Preview"][idx]
            samples[idx].date = Date().addingTimeInterval(-Double(idx * 132 + 4))
        }
        s.clips = samples
        s.change(s.main) { $0.items = [landscape, third, second, samples[0]] }
        s.player.title = "Afterglow"
        s.player.artist = "Night Drive"
        s.player.cover = cover
        s.player.duration = 235
        s.player.progress = 67
        s.player.active = true
        try render("Playing", island)
        let demo = Player()
        demo.source = "Local"
        demo.title = "Afterglow"
        demo.artist = "Night Drive"
        demo.cover = cover
        demo.tracks = ["Harbour Lights", "Daybreak", "Low Tide", "Far Away"].map {
            URL(fileURLWithPath: "/tmp/" + $0 + ".m4a")
        }
        let queueModel = IslandState()
        queueModel.expanded = true
        queueModel.upNext = true
        try expect(queueModel.ownsScroll(depth: 195, compact: true)
            && queueModel.containsExpanded(x: 110, depth: 205, compact: true),
            "Up Next fits inside the notch and receives scroll input")
        try render("Up Next", IslandView(model: queueModel, p: demo, timer: s.timer, sys: s.system)
            .background(Color(red: 0.22, green: 0.31, blue: 0.43)))
        queueModel.expanded = false
        try expect(!queueModel.upNext && queueModel.height(for: .home) == queueModel.bar + 114,
            "The queue closes when the shelf closes")
        queueModel.upNext = true
        queueModel.page = .tray
        try expect(!queueModel.upNext, "Changing shelf pages dismisses Up Next")
        m.pill = true
        m.safeWidth = 24
        try render("Compact island", island)
        m.pill = false
        m.safeWidth = 172
        try render(
            "Widget Gallery",
            SettingsView(tab: .shelf).environmentObject(s).frame(width: 746, height: 574).surface())
        for tool in [Tool.center, .music, .ribbon] {
            let sz = tool.panelSize()
            try render(
                "Playing " + tool.rawValue,
                PanelContent(tool: tool).environmentObject(s).frame(width: sz.width, height: sz.height)
                    .padding(20).background(KnotchBackdrop()))
        }
        m.page = .clipboard
        try render(
            "Clipboard shelf",
            IslandView(model: m, p: s.player, timer: s.timer, sys: s.system).environmentObject(s).frame(
                width: 882, height: 336, alignment: .top
            ).background(KnotchBackdrop()))
        try expect(
            NetworkMeter.rate(2400) == "2.4 KB/s" && NetworkMeter.rate(1_900_000) == "1.9 MB/s",
            "System monitor rate units")
        s.system.disk = 0.8
        s.system.ramHistory = (0..<48).map { 0.53 + 0.03 * sin(Double($0) / 12) }
        s.system.cpuHistory = (0..<48).map { 0.27 + 0.08 * sin(Double($0)) + 0.04 * cos(Double($0) / 2) }
        s.system.traffic.download = 645000
        s.system.traffic.upload = 93500
        s.system.traffic.history = s.system.cpuHistory
        try render(
            "System Page",
            CommandView(player: s.player, timer: s.timer, sys: s.system, systemPage: true).environmentObject(
                s
            ).frame(width: 342, height: 300).background(Glass()).knotchStyle().background(KnotchBackdrop()))
        if ProcessInfo.processInfo.environment["RENDER_MOTION"] == "1" { try exportMotion(out, s) }
        print("All checks finished")
    }
}

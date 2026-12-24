import AppKit
import Combine
import SwiftUI

@MainActor func verifyPlayback(artwork: Data, root: URL, out: URL) throws {
    let s = Store(root: root.appendingPathComponent("playback"))
    let player = s.player
    let now = Date()
    func verify(_ condition: Bool, _ message: String) throws {
        guard condition else { throw KnotchError.message(message) }
        print("PASS · " + message)
    }
    let demoSongs = [
        SharedQueue.Song(title: "Past", artist: "A", current: false),
        SharedQueue.Song(title: "Present", artist: "B", current: true),
        SharedQueue.Song(title: "Next", artist: "C", current: false),
        SharedQueue.Song(title: "Later", artist: "D", current: false),
    ]
    for bundle in ["com.apple.Music", "com.spotify.client", "com.apple.Safari", "com.google.Chrome", "other.player"] {
        var track = PlaybackSample(bundle: bundle, title: "Present", artist: "B", playing: true,
            duration: 123, elapsed: 2, measured: now)
        let snapshot = SharedQueue(bundle: bundle, songs: demoSongs)
        try verify(snapshot.upcoming(for: track).map(\.title) == ["Next", "Later"],
            "Only upcoming items shown for " + bundle)
        track.bundle = "changed"
        try verify(snapshot.upcoming(for: track).isEmpty, "Discard stale queue after leaving " + bundle)
        track.bundle = bundle
        track.title = "Another song"
        try verify(snapshot.upcoming(for: track).isEmpty, "Reject stale track in " + bundle)
    }
    let browserTrack = PlaybackSample(bundle: "com.apple.Safari", title: "Present", artist: "B", playing: true,
        duration: 123, elapsed: 2, measured: now)
    let unmarked = demoSongs.map { SharedQueue.Song(title: $0.title, artist: $0.artist, current: false) }
    try verify(SharedQueue(bundle: browserTrack.bundle, songs: unmarked).upcoming(for: browserTrack).map(\.title)
        == ["Next", "Later"], "Find a unique current song when a player omits the playing flag")
    try verify(SharedQueue(bundle: browserTrack.bundle, songs: unmarked + unmarked).upcoming(for: browserTrack).isEmpty,
        "Do not guess when unmarked titles repeat")
    try verify(YouTubePlaylist.supports(bundle: "com.apple.Safari.WebApp.abc", name: "YouTube") &&
        !YouTubePlaylist.supports(bundle: "com.apple.Safari.WebApp.abc", name: "Other") &&
        !YouTubePlaylist.supports(bundle: "com.apple.Music", name: "Music"), "Limit playlist access to supported players")
    func watch(_ id: String, _ index: Int?, _ list: String = "PL123") -> YouTubePlaylist.Video {
        let base = "https://www.youtube.com/watch?v=\(id)&list=\(list)"
        return YouTubePlaylist.Video(URL(string: base + (index.map { "&index=\($0)" } ?? ""))!)!
    }
    let links: [YouTubePlaylist.Link] = [
        .init(video: watch("previous", 29), title: "Before"),
        .init(video: watch("current", 30), title: "Present"),
        .init(video: watch("later", 32), title: "Last"),
        .init(video: watch("ad", 31, "Other"), title: "Elsewhere"),
        .init(video: watch("next", 31), title: ""),
        .init(video: watch("next", 31), title: "Next"),
        .init(video: watch("missing", 34), title: "Unreachable")
    ]
    func upcoming(_ page: YouTubePlaylist.Video, _ title: String, _ rows: [YouTubePlaylist.Link]) -> [String] {
        YouTubePlaylist.upcoming(page: page, pageTitle: "(2) Present - YouTube", track: title, links: rows).map(\.title)
    }
    try verify(upcoming(watch("current", nil), "Present", links) == ["Next", "Last"],
        "YouTube playlist at track 30 handles duplicates, gaps and unrelated lists")
    try verify(upcoming(watch("current", 30), "Present", Array(links.dropFirst(2))) == ["Next", "Last"],
        "Use watch page title and index when the selected row has no link")
    try verify(upcoming(watch("current", 30), "Changed", links).isEmpty &&
        upcoming(watch("current", 31), "Present", links).isEmpty, "Ignore a stale tab or conflicting playlist position")
    try verify(upcoming(watch("later", 32), "Last", links).isEmpty &&
        upcoming(watch("current", nil), "Present", links + [.init(video: watch("current", 12), title: "Present")]).isEmpty,
        "Do not suggest tracks beyond the end or guess between repeated videos")
    try verify(YouTubePlaylist.Video(URL(string: "https://youtube.com.example/watch?v=ab&list=p")!) == nil &&
        YouTubePlaylist.Video(URL(string: "https://www.youtube.com/watch?v=ab")!) == nil,
        "Require YouTube watch links with a playlist")
    // Opaque node identities only. All attributes come from the fixture, never a running player.
    let nodes = (1...6).map { AXUIElementCreateApplication(pid_t($0)) }
    let watchPage = "https://www.youtube.com/watch?v=current&list=PL123&index=30"
    var tree: [[String: Any]] = [
        ["AXRole": "AXWindow", "AXChildren": [nodes[1]]],
        ["AXRole": "AXWebArea", "AXDocument": watchPage, "AXTitle": "Present - YouTube",
         "AXChildren": [nodes[2]]],
        ["AXRole": "AXGroup", "AXChildren": [nodes[3]]],
        ["AXRole": "AXLink", "AXURL": "https://www.youtube.com/watch?v=next&list=PL123&index=31",
         "AXChildren": [nodes[4], nodes[5]]],
        ["AXRole": "AXStaticText", "AXValue": "3:42"],
        ["AXRole": "AXStaticText", "AXValue": "Next"]
    ]
    var reader = YouTubePlaylist.Reader()
    reader.fixture = { item in tree[nodes.firstIndex(where: { CFEqual($0, item) })!] }
    try verify(reader.findPlayer(window: nodes[0], track: "Present").first?.title == "Next",
        "Read a nested playlist link and skip its duration")
    tree[1]["AXLinkUIElements"] = [nodes[3]]
    tree[1]["AXChildren"] = nil
    tree[3]["AXDescription"] = "Next via direct link"
    try verify(reader.findPlayer(window: nodes[0], track: "Present").first?.title == "Next via direct link",
        "Read a playlist from a web area that provides links directly")
    tree[1]["AXDocument"] = "https://example.org/"
    try verify(reader.findPlayer(window: nodes[0], track: "Present").isEmpty,
        "Ignore unrelated pages even when they embed a playlist link")
    tree[0]["AXDocument"] = "https://www.youtube.com/watch?v=current"
    tree[0]["AXTitle"] = "(4) Present - YouTube"
    tree[1]["AXTitle"] = nil
    tree[1]["AXLinkUIElements"] = [nodes[2], nodes[3]]
    tree[1]["AXChildren"] = [nodes[4]]
    tree[2] = ["AXRole": "AXLink", "AXURL": "https://www.youtube.com/watch?v=decoy", "AXTitle": "Suggestion"]
    tree[3] = ["AXRole": "AXLink", "AXURL": "https://www.youtube.com/watch?v=song", "AXTitle": "Coming up"]
    tree[4] = ["AXRole": "AXButton", "AXURL": "https://www.youtube.com/watch?v=song",
               "AXDescription": "Next (SHIFT+n)"]
    try verify(reader.findPlayer(window: nodes[0], track: "Present").isEmpty,
        "A window URL never overrides an unrelated web area")
    tree[1]["AXDocument"] = nil
    try verify(reader.findPlayer(window: nodes[0], track: "Present").map(\.title) == ["Coming up"],
        "Resolve the player’s explicit Next link by video ID without playlist indices")
    try verify(reader.findPlayer(window: nodes[0], track: "Different").isEmpty,
        "Reject a Next link when the current playback title changes")
    tree[4]["AXDescription"] = "Suivant"
    try verify(reader.findPlayer(window: nodes[0], track: "Present").isEmpty,
        "A recommendation alone never counts as a Next link")
    tree[4]["AXDOMClassList"] = ["ytp-next-button"]
    try verify(reader.findPlayer(window: nodes[0], track: "Present").first?.title == "Coming up",
        "Recognize a localized YouTube Next button by its player class")
    tree[4]["AXURL"] = "https://www.youtube.com/watch?v=unknown"
    try verify(reader.findPlayer(window: nodes[0], track: "Present").isEmpty,
        "Do not invent the title of an unavailable Next target")
    var frame: [String: Any] = ["playing": true, "title": "Song", "queueIndex": 4, "totalQueueCount": 10]
    try verify(PlaybackSample.decode(frame)?.queuePosition == .init(index: 4, count: 10),
        "Queue position remains available without shared titles")
    frame["queueIndex"] = 10
    try verify(PlaybackSample.decode(frame)?.queuePosition == nil, "Ignore invalid queue positions")
    let controls = Player()
    var requests: [[String]] = []
    var answer: ((Bool) -> Void)?
    controls.feed.commandFixture = { args, completion in
        requests.append(args)
        answer = completion
    }
    controls.toggle()
    try verify(
        requests == [["send", "--force", "0"]], "First play click reaches transport without a live stream")
    answer?(true)
    let seed: [String: Any] = ["playing": true, "title": "Fixture", "bundleIdentifier": "com.apple.Music"]
    controls.apply(PlaybackSample.decode(seed)!)
    controls.toggle()
    try verify(requests.last?.last == "1", "Active track gets an explicit pause command")
    answer?(false)
    try verify(requests.count == 3 && requests.last?.last == "2", "Rejected pause tries toggle once")
    answer?(true)
    var paused = seed
    paused["playing"] = false
    controls.apply(PlaybackSample.decode(paused)!)
    controls.toggle()
    let resumeReply = answer
    try verify(
        requests.count == 4 && requests.last?.last == "0", "Paused track gets an explicit resume command")
    var onlyToggle = seed
    onlyToggle["supportedCommands"] = [["id": 2, "enabled": true], ["id": 1, "enabled": false]]
    controls.apply(PlaybackSample.decode(onlyToggle)!)
    resumeReply?(false)
    try verify(requests.count == 4, "Late rejection cannot reverse a confirmed state change")
    controls.toggle()
    answer?(true)
    try verify(
        requests.count == 5 && requests.last?.last == "2", "Toggle-only player receives one supported command"
    )
    controls.toggle()
    try verify(requests.count == 5, "Rapid click waits for the first playback confirmation")
    controls.apply(PlaybackSample.decode(paused)!)
    try verify(
        requests.count == 6 && requests.last?.last == "0", "Second click resumes after pause confirmation")
    controls.setAutomatic(false)
    answer?(false)
    try verify(requests.count == 6, "Changing source discards an in-flight retry")
    controls.stop()
    let model = IslandState()
    func layout() -> ActivityLayout { ActivityLayout(s, model: model) }
    func render<V: View>(_ key: String, _ content: V) throws {
        let host = NSHostingView(rootView: content.environmentObject(s))
        host.frame = NSRect(origin: .zero, size: host.fittingSize)
        host.layoutSubtreeIfNeeded()
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
            throw KnotchError.message(key)
        }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        print(key, bitmap.size)
        try bitmap.representation(using: .png, properties: [:])!.write(
            to: out.appendingPathComponent(key + ".png"))
    }
    let island = IslandView(model: model, p: player, timer: s.timer, sys: s.system)
        .frame(width: 882, height: 124, alignment: .top).clipped().background(KnotchBackdrop())
    try verify(
        player.source == "Auto" && s.prefs.automaticMedia != false, "Automatic playback is on by default")
    try verify(Keys.reserved(12, 256) && Keys.reserved(13, 256), "Shortcuts reserve Command-Q and Command-W")
    try render("Idle Dashboard", SettingsView().frame(width: 888, height: 650).surface(13))
    try verify(layout().primary == .quiet && layout().width == 0 && layout().extraWidth == 0,
        "Idle shelf reserves no visible space")
    try render("Idle hidden", island)
    model.pill = true
    try verify(model.containsIdle(x: 0, depth: 1) && !model.containsIdle(x: 0, depth: 10),
        "Idle pill only activates at the top edge")
    try render("Idle pill hidden", island)
    model.pill = false
    model.cutoutSize = CGSize(width: 164, height: 32)
    try verify(model.containsIdle(x: 80, depth: 31) && !model.containsIdle(x: 84, depth: 20),
        "Idle pointer target stays within the physical cutout")
    // Exercise the live view, not the GIF renderer. A fade-only insertion has
    // no collapsed geometry to interpolate from on the first hover.
    var measurements: [(CGSize, Animation?)] = []
    let shelf = IslandView(model: model, p: player, timer: s.timer, sys: s.system,
        measureShelf: { measurements.append(($0, $1)) }).environmentObject(s)
    let host = NSHostingView(rootView: shelf)
    host.frame = NSRect(origin: .zero, size: host.fittingSize)
    host.layoutSubtreeIfNeeded()
    try verify(measurements.first?.0 == model.idleTarget, "Hidden shelf retains cutout geometry before hover")
    let expanded = CGSize(width: model.span(for: .home), height: model.height(for: .home))
    // Reverse twice before either spring has settled.
    for opening in [true, false, true, false] {
        measurements.removeAll()
        model.expanded = opening
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        host.layoutSubtreeIfNeeded()
        let target = opening ? expanded : model.idleTarget
        let expected: Animation? = s.reduce ? nil :
            ShelfMotion(opening: opening, speed: s.prefs.speed).animation
        try verify(measurements.contains { $0.0 == target && $0.1 == expected },
            opening ? "Hover expands with the configured spring" : "Closing returns to the cutout with the configured spring")
    }
    for speed in [0.6, 1.0, 1.6] {
        for target: CGFloat in [264, 32, 5] {
            let motion = ShelfMotion(opening: target == 264, speed: speed)
            let spring = Spring(response: motion.response, dampingRatio: motion.damping)
            let samples = (0...144).map { frame in
                spring.value(fromValue: 0.0, toValue: 1.0, initialVelocity: 0, time: Double(frame) / (120 * speed))
            }
            let peak = samples.max() ?? 0
            let second = samples[38...70].min() ?? 1
            try verify((1.16...1.22).contains(peak) && second < 0.98 && abs(samples[144] - 1) < 0.001,
                "Shelf overshoots, rebounds and settles at speed \(speed) for height \(target)")
            if !motion.opening {
                let low = ShelfMotion.bounded(264 - (264 - target) * peak, compact: target)
                try verify(low > 0 && low < target, "Closing spring stays visible at \(target) points")
            }
        }
    }
    s.add([.text("Saved")], to: s.main)
    try verify(layout().primary == .quiet && s.tray(s.main).items.count == 1,
        "Stored tray items remain accessible without a persistent badge")
    s.showVolume(0.4, muted: false)
    try verify(layout().showingVolume, "Volume wakes the hidden shelf")
    s.dismissVolume()
    try verify(layout().width == 0, "Volume dismissal returns to hidden idle")
    s.change(s.main) { $0.items.removeAll() }
    let oldGlass = s.prefs.solidGlass
    s.prefs.solidGlass = true
    try render("Solid Dashboard", SettingsView().frame(width: 760, height: 570).surface(13))
    s.prefs.solidGlass = oldGlass
    var packet: [String: Any] = [
        "title": "Afterglow", "artist": "Night Drive", "playing": true,
        "durationMicros": 235_000_000, "elapsedTimeMicros": 65_000_000,
        "timestampEpochMicros": Int((now.timeIntervalSince1970 - 2) * 1e6), "playbackRate": 1.0,
        "artworkData": artwork.base64EncodedString(), "bundleIdentifier": "com.brave.Browser.helper",
        "parentApplicationBundleIdentifier": "com.brave.Browser",
    ]
    var bytes = try JSONSerialization.data(withJSONObject: ["type": "data", "diff": false, "payload": packet])
    bytes.append(10)
    var lines = PlaybackLines()
    var events = 0
    for i in stride(from: 0, to: bytes.count, by: 381) {
        lines.push(bytes.subdata(in: i..<min(bytes.count, i + 381))) { event in
            events += 1
            if let event { player.apply(event, now: now) }
        }
    }
    try verify(
        events == 1 && player.title == "Afterglow" && player.active && player.cover != nil
            && player.sample?.bundle == "com.brave.Browser",
        "Fragmented browser event, artwork and parent app")
    try verify(
        player.duration == 235 && abs(player.progress - 67) < 0.05 && layout().detailed,
        "Elapsed time, duration and new-track banner")
    let cover = player.cover
    var redundant = 0
    let observer = player.objectWillChange.sink { _ in redundant += 1 }
    lines.push(bytes) { if let event = $0 { player.apply(event, now: now) } }
    observer.cancel()
    try verify(
        cover === player.cover && redundant == 0,
        "Duplicate player snapshots reuse artwork without republishing metadata")
    try render("Song starting", island)
    s.timer.toggle()
    try verify(layout().primary == .timer && layout().tile == .song, "Timer and song coexist")
    try render("Live Activities", SettingsView().frame(width: 888, height: 650).surface(13))
    let square = layout().tileRect
    try verify(square.maxX < -layout().width / 2 && square.width == square.height &&
        layout().containsCompanion(x: square.midX, depth: square.midY) &&
        !layout().containsCompanion(x: square.maxX + 2, depth: square.midY) && layout().extraWidth == 0,
        "Album has its own left square and the gap passes clicks through")
    try render("Song with timer", island)
    player.banner = false
    s.recording = true
    try verify(
        layout().primary == .voice && layout().tile == .song && layout().extras.contains(.timer),
        "Recording, music and timer fit together")
    try render("Simultaneous activities", island)
    let previous = layout()
    s.showVolume(0.63, muted: false)
    try verify(layout().showingVolume && layout().width == model.safeWidth + 108
        && layout().extras.isEmpty && layout().extraWidth == 0,
        "Compact volume hides every companion and its hit area")
    try render("Volume", island)
    s.showVolume(0.9, muted: true)
    try verify(s.volumeNotice?.level == 0 && layout().extras.isEmpty, "Mute keeps the volume display exclusive")
    try render("Muted", island)
    s.dismissVolume()
    try verify(layout() == previous, "Music, timer and recording return after volume changes")
    s.tell("capslock.fill", "Caps Lock on")
    let alert = layout()
    s.showVolume(1, muted: false)
    s.dismissVolume()
    try verify(layout() == alert && !alert.extras.isEmpty, "Other alerts retain normal companion behavior")
    s.notice = nil
    s.prefs.hud = false
    s.showVolume(0.5, muted: false)
    try verify(layout() == previous, "Disabled volume alerts leave playback alone")
    s.prefs.hud = true
    s.recording = false
    s.timer.reset(25)
    player.tick(now: now.addingTimeInterval(4))
    try verify(abs(player.progress - 71) < 0.05, "Playback advances between events")
    packet["playing"] = false
    packet["elapsedTimeMicros"] = 71_000_000
    player.apply(PlaybackSample.decode(packet)!, now: now)
    player.tick(now: now.addingTimeInterval(6))
    try verify(
        !player.active && layout().primary == .quiet && player.progress == 71,
        "Pause hides the idle notch and preserves position")
    player.lost()
    packet["playing"] = true
    packet["title"] = "City Lights"
    packet["artworkData"] = nil
    player.apply(PlaybackSample.decode(packet)!)
    try verify(
        player.active && player.banner && player.title == "City Lights",
        "Track change cancels an intervening clear")
    player.clear()
    try verify(
        layout().primary == .quiet && player.cover == nil && player.duration == 0,
        "Stopped playback clears the activity")
    var clears = 0
    lines.push(Data("invalid\n{\"type\":\"data\",\"payload\":{},\"diff\":false}\n".utf8)) {
        if $0 == nil { clears += 1 }
    }
    try verify(clears == 1, "Malformed messages skipped and empty stream event recognized")
    let sample = PlaybackSample.notification(
        ["Player State": "Playing", "Name": "Ocean", "Duration": 204000], bundle: "com.spotify.client")
    try verify(sample?.duration == 204 && sample?.playing == true, "Spotify fallback notification")
    player.setAutomatic(false)
    player.apply(sample!)
    try verify(player.source == "Local" && player.sample == nil, "Disabling detection ignores media events")
    s.trialUntil = Date().addingTimeInterval(6)
    try verify(layout().primary == .test, "Notch test without any music")
    try render("Notch test", island)
    model.pill = true
    model.safeWidth = 24
    try render("Island test", island)
    player.stop()
}

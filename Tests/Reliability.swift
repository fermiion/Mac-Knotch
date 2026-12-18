import AppKit

@MainActor func verifyReliability(_ root: URL, _ check: (Bool, String) throws -> Void) throws {
    let dir = root.appendingPathComponent("audit").standardizedFileURL
    let s = Store(root: dir)
    let c = s.clipboard
    s.prefs.excluded = "Excluded, com.example.private"
    try check(
        !c.allows(name: "Other", bundle: "com.example.other", stable: false)
            && !c.allows(name: "Other", bundle: "com.example.private", stable: true)
            && !c.allows(name: "Excluded", bundle: "", stable: true)
            && c.allows(name: "Other", bundle: "", stable: true),
        "Skip ambiguous and excluded clipboard sources")
    c.record([.text("sample")], source: "First")
    s.clips[0].pinned = true
    c.record([.text("sample")], source: "Second")
    try check(
        s.clips.count == 1 && s.clips[0].source == "Second" && s.clips[0].pinned,
        "Duplicate clip updates source and keeps pin")
    c.record((1...40).map { .text(String($0)) }, source: "Test")
    c.setLimit(25)
    try check(s.clips.count == 25 && s.clips.first?.pinned == true, "History reduction applies immediately")
    let old = dir.appendingPathComponent("before")
    let new = dir.appendingPathComponent("after")
    s.clips = [.item(old)]
    s.files.updateClipPaths(from: old, to: new)
    try check(s.clips.first?.value == new.standardizedFileURL.path, "Rename refreshes clipboard references")
    let dest = try s.files.generated("same.png")
    let other = try s.files.generated("same.png")
    try check(dest != other, "Concurrent exports reserve distinct paths")
    s.files.release(dest)
    s.files.release(other)
    try Data([0]).write(to: c.file)
    c.persistence(false) { _ in throw CocoaError(.fileWriteNoPermission) }
    try check(
        s.prefs.pendingClipDeletion == true && !s.prefs.savedClips,
        "Failed deletion pauses saving and offers retry")
    c.persistence(false)
    try check(
        !FileManager.default.fileExists(atPath: c.file.path) && s.prefs.pendingClipDeletion != true,
        "Retry deletes old archive and clears pending flag")
    c.persistence(false)
    try check(s.prefs.pendingClipDeletion != true, "Deleting an absent clipboard archive succeeds")
    s.newTray()
    s.newTray()
    s.data.trays.remove(at: 2)
    s.newTray()
    try check(Set(s.data.trays.map(\.name)).count == 4, "Tray names remain distinct after deleting a tray")
    s.timer.reset(5, rest: true)
    s.timer.resetCurrent(s.prefs)
    try check(
        s.timer.resting && s.timer.left == 60 * s.prefs.breakMinutes, "Dashboard reset preserves break mode")
    try check(
        Calculate.result("2 3+4") == nil && Calculate.result("1 .5") == nil
            && Calculate.result(" 2 + 3 ") == "5",
        "Calculator rejects split numbers and accepts spaced operators")
    let player = s.player
    var calls = [String]()
    var failures = 0
    player.failure = { _ in failures += 1 }
    player.feed.commandFixture = { args, done in
        calls.append(args.last!)
        done(true)
    }
    player.apply(PlaybackSample.decode(["title": "A", "playing": true])!)
    player.toggle()
    player.transportExpired()
    try check(
        calls == ["1"] && failures == 1 && player.active,
        "Unconfirmed pause reports failure without blindly toggling")
    player.toggle()
    player.toggle()
    player.apply(PlaybackSample.decode(["title": "B", "playing": false])!)
    try check(calls == ["1", "1"], "Track change cancels queued playback intent")
    player.stop()
    func wait(_ seconds: Double) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }
    func until(_ condition: () -> Bool) {
        let end = Date().addingTimeInterval(5)
        while !condition() && Date() < end { wait(0.05) }
    }
    let target = s.floating
    for n in 0...1 {
        let dest = try s.files.generated("both.txt")
        s.files.background(dest, target) { try Data([UInt8(n)]).write(to: $0) }
    }
    until { s.busy == 0 }
    let outputs = try s.tray(target).items.compactMap(\.file).map { try Data(contentsOf: $0) }
    try check(Set(outputs) == [Data([0]), Data([1])], "Two concurrent writes publish both payloads")
    let watch = dir.appendingPathComponent("watch")
    try FileManager.default.createDirectory(at: watch, withIntermediateDirectories: true)
    try Data().write(to: watch.appendingPathComponent("existing"))
    s.prefs.directory = watch.path
    s.files.watch()
    until { s.files.known != nil }
    let file = watch.appendingPathComponent("new")
    try Data().write(to: file)
    until { !s.tray(s.main).items.isEmpty }
    try check(
        s.tray(s.main).items.map(\.value) == [file.path],
        "Watcher ignores existing files and collects new ones")
    s.prefs.directory = ""
    s.files.watch()
    let recorder = s.screenRecorder
    recorder.process = Process()
    var reply: Bool?
    recorder.finishForQuit({ reply = $0 }, timeout: 0.05)
    try check(reply == nil, "Quit waits for the recording callback")
    wait(0.15)
    try check(reply == false, "A stalled recording cancels quit after the deadline")
    let movie = try s.files.generated("test.mov")
    try Data([1]).write(to: movie)
    recorder.finishForQuit { _ in
        reply = s.tray(s.main).items.contains { $0.value == movie.standardizedFileURL.path }
    }
    recorder.finished(s, path: movie)
    try check(reply == true, "Recording is added to tray before deferred quit reply")
    s.archive.flush()
}

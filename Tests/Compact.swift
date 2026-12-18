import AppKit
import Combine

@MainActor func verifyCompactShelf(_ root: URL) throws {
    func check(_ condition: Bool, _ description: String) throws {
        guard condition else { throw KnotchError.message(description) }
        print("PASS · " + description)
    }
    let url = root.appendingPathComponent("upgrade")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    let path = url.appendingPathComponent("library.json")
    let clean = Store(root: url)
    try check(
        clean.prefs.playerOnly && clean.prefs.quickIcons == false, "Fresh install uses a music-only shelf")
    var old = Library()
    old.preferences.home = [.music, .focus]
    old.preferences.quickIcons = true
    old.preferences.focusMinutes = 41
    old.trays[0].items = [Entry.text("Test item")]
    try JSONEncoder().encode(old).write(to: path)
    let updated = Store(root: url)
    try check(
        updated.prefs.playerOnly && updated.prefs.focusMinutes == 41
            && updated.data.trays[0].items == old.trays[0].items,
        "Upgrade preserves the tray and timer settings while removing the old timer and icons")
    updated.prefs.home = [.music, .focus]
    updated.prefs.quickIcons = true
    updated.archive.flush()
    let edited = Store(root: url)
    try check(
        edited.prefs.home == [.music, .focus] && edited.prefs.quickIcons == true,
        "Restoring widgets manually survives relaunch")
    edited.prefs.applyHomePreset(Tool.presets[0].1)
    try check(
        edited.prefs.playerOnly && edited.prefs.quickIcons == false, "Reset restores the compact player")
    edited.archive.flush()
    old.preferences.home = [.music, .focus, .files]
    old.preferences.quickIcons = nil
    try JSONEncoder().encode(old).write(to: path)
    try check(Store(root: url).prefs.playerOnly, "Legacy three-widget default upgrades")
    old.preferences.home = [.notes, .music]
    old.preferences.quickIcons = true
    try JSONEncoder().encode(old).write(to: path)
    let custom = Store(root: url)
    try check(
        custom.prefs.home == [.notes, .music] && custom.prefs.quickIcons == true,
        "Custom layouts keep their order and shortcut preference")

    let model = IslandState()
    let depth = model.height(for: .home)
    try check(
        model.span(for: .home) == 392 && depth == model.bar + 114
            && model.span(for: .home, compact: false) > 600,
        "Compact player and wider custom layouts have independent sizes")
    try check(
        model.containsExpanded(x: 150, depth: 80, compact: true)
            && !model.containsExpanded(x: 190, depth: 80, compact: true)
            && model.containsExpanded(x: 190, depth: 80, compact: false),
        "Pointer area follows the displayed player width")
    try check(
        model.containsExpanded(x: 70, depth: depth + 18, compact: true)
            && !model.containsExpanded(x: 130, depth: depth + 18, compact: true)
            && !model.containsExpanded(x: 0, depth: depth + 50, compact: true),
        "Page controls stay reachable and clicks pass through beside and below them")
    model.over = true
    try check(ActivityLayout(clean, model: model).width == 0,
        "No blank bar during idle hover delay")
    model.over = false
    clean.trialUntil = Date().addingTimeInterval(6)
    let activeLayout = ActivityLayout(clean, model: model)
    model.over = true
    try check(
        ActivityLayout(clean, model: model).width - activeLayout.width == 4 && model.hoverLift == 1,
        "Smaller hover expansion for visible activities")
    clean.trialUntil = nil
    model.pill = true
    try check(
        model.span(for: .home) == 348 && model.containsExpanded(x: 160, depth: 60, compact: true),
        "Island mode keeps the same usable player width")

    let info = SystemInfo()
    let a = UUID()
    let b = UUID()
    info.info()
    try check(info.cpuHistory.isEmpty && info.ramHistory.isEmpty, "Hidden stats skip detailed sampling")
    info.beginMetrics(a)
    info.beginMetrics(a)
    info.beginMetrics(b)
    info.endMetrics(a)
    info.info()
    info.endMetrics(b)
    info.info()
    try check(
        info.cpuHistory.count == 2 && info.ramHistory.count == 2,
        "Multiple stats views share samples and stop after the last one closes")

    let player = Player()
    player.start(automatic: false)
    defer { player.stop() }
    try check(player.timer == nil, "Local queue at rest has no playback timer")
    player.active = true
    let ticking = player.timer
    try check(ticking?.isValid == true, "Playback starts the clock")
    var parentEvents = 0
    var positionEvents = 0
    let metadata = player.objectWillChange.sink { _ in parentEvents += 1 }
    let clock = player.clock.objectWillChange.sink { _ in positionEvents += 1 }
    for i in 1...100 {
        player.progress = Double(i)
        player.progress = Double(i)
    }
    try check(
        positionEvents == 100 && parentEvents == 0,
        "100 elapsed-time updates produce zero player-wide refreshes and ignore repeated values")
    player.lyrics = SongLine.parse("[00:10.00]A\n[00:20.00]B")
    let last = player.currentLine
    player.progress = 18
    let first = player.currentLine
    player.progress = 8
    try check(
        last == "B" && first == "A" && player.currentLine.isEmpty,
        "Lyric line follows playback and backward seeks")
    metadata.cancel()
    clock.cancel()
    player.active = false
    try check(ticking?.isValid == false && player.timer == nil, "Pause invalidates the playback clock")
}

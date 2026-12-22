import AppKit
import Foundation
import SwiftUI

enum Page: String, CaseIterable, Identifiable, Codable {
    case home = "Home"
    case tray = "File Tray"
    case widgets = "Widgets"
    case clipboard = "Clipboard"
    var id: Self { self }
    var icon: String {
        switch self {
        case .home: "house.fill"
        case .tray: "tray.fill"
        case .widgets: "square.grid.2x2.fill"
        case .clipboard: "doc.on.doc.fill"
        }
    }
}
enum Tool: String, CaseIterable, Identifiable, Codable {
    case ribbon = "Clipboard Ribbon"
    case record = "Record Screen"
    case tasks = "Tasks"
    case desk = "Desk Clock"
    case launcher = "Launcher"
    case clipboard = "Clipboard"
    case files = "File Tray"
    case floating = "Floating Tray"
    case music = "Now Playing"
    case notes = "Notes"
    case focus = "Pomodoro"
    case stats = "System Stats"
    case calendar = "Calendar"
    case clock = "Clock"
    case capture = "Screenshot"
    case ocr = "Text Capture"
    case camera = "Camera"
    case memo = "Voice Memo"
    case pick = "Pick Color"
    case qr = "QR Code"
    case awake = "Stay Awake"
    case calc = "Calculator"
    case emoji = "Emoji"
    case audio = "Audio"
    case breathe = "Breather"
    case prompt = "Teleprompter"
    case ring = "Action Ring"
    case snap = "Window Snap"
    case center = "Command Center"
    case settings = "Settings"
    case home = "Shelf"
    case widgets = "Widgets"
    case add = "Add Files"
    case newTray = "New Tray"
    var id: Self { self }
    var icon: String {
        switch self {
        case .ribbon: "rectangle.stack.fill"
        case .record: "record.circle"
        case .tasks: "checklist"
        case .desk: "rectangle.inset.filled"
        case .launcher: "magnifyingglass"
        case .clipboard: "clipboard.fill"
        case .files: "tray.fill"
        case .floating: "square.on.square"
        case .music: "music.note"
        case .notes: "note.text"
        case .focus: "timer"
        case .stats: "waveform.path.ecg"
        case .calendar: "calendar"
        case .clock: "clock.fill"
        case .capture: "viewfinder"
        case .ocr: "text.viewfinder"
        case .camera: "camera.fill"
        case .memo: "mic.fill"
        case .pick: "eyedropper"
        case .qr: "qrcode"
        case .awake: "cup.and.saucer.fill"
        case .calc: "plus.forwardslash.minus"
        case .emoji: "face.smiling"
        case .audio: "speaker.wave.2.fill"
        case .breathe: "wind"
        case .prompt: "text.alignleft"
        case .ring: "circle.grid.2x2.fill"
        case .snap: "rectangle.split.2x1"
        case .center: "switch.2"
        case .settings: "gearshape.fill"
        case .home: "house.fill"
        case .widgets: "square.grid.2x2.fill"
        case .add: "plus"
        case .newTray: "plus.square.on.square"
        }
    }
    var tint: Color {
        switch self {
        case .calendar, .music, .memo, .record: .rose
        case .focus, .awake, .emoji: .apricot
        case .clipboard, .stats, .breathe, .ocr, .tasks, .ribbon: .sea
        case .notes, .calc: .lemon
        case .files, .floating, .clock, .audio, .add, .newTray: .sky
        default: .iris
        }
    }
    static let available: [Tool] = [
        .music, .focus, .files, .calendar, .notes, .clipboard, .stats, .clock, .audio, .awake, .memo,
        .breathe, .camera, .ocr, .capture, .launcher,
    ]
    static let tiles = allCases.filter { ![.center, .settings, .widgets].contains($0) }
    static let presets: [(String, [Tool])] = [
        ("Now Playing", [.music]), ("Minimal", [.clock, .files]),
        ("Studio", [.music, .audio, .notes]),
        ("Writing", [.notes, .focus, .clipboard, .clock]),
        ("Essentials", [.calendar, .stats, .files, .awake]),
        ("Media", [.music, .files]), ("Focus", [.focus, .calendar, .notes]),
    ]
    static let layouts: [(String, [Tool])] = [
        (
            "Everyday",
            [
                .files, .floating, .clipboard, .notes, .focus, .calendar, .capture, .ocr, .music, .stats,
                .awake, .ring,
            ]
        ),
        ("Strip", [.files, .clipboard, .capture, .notes]),
        ("Sound", [.music, .audio, .memo, .awake, .prompt, .clock, .files, .floating]),
        ("Create", [.capture, .ocr, .camera, .pick, .qr, .memo, .notes, .prompt]),
        ("Work", [.focus, .calendar, .notes, .clock, .snap, .stats, .awake, .calc]),
        ("Organize", [.files, .add, .floating, .newTray, .clipboard, .launcher, .notes, .calendar]),
        ("Everything", tiles),
    ]
}
struct Shortcut: Codable, Equatable {
    var code: UInt32
    var mask: UInt32
    var label: String
}
enum IslandMode: String, Codable, CaseIterable {
    case auto = "Automatic"
    case notch = "Notch"
    case pill = "Island"
}
struct Preferences: Codable {
    var shape = IslandMode.auto
    var hover = true, allDisplays = true, jiggle = true, hud = true, hideAfterDrag = false
    var delay = 0.16, speed = 1.0, closeDelay = 0.55
    var home: [Tool] = Tool.presets[0].1
    var tiles: [Tool] = Tool.layouts[0].1
    var size: [String: Int] = [:]
    var shortcuts: [String: Shortcut] = [:]
    var clipboard = false, savedClips = false, externalMedia = false, calendars = false
    var excluded = "1Password, Bitwarden, Passwords, KeePassXC"
    var pendingClipDeletion: Bool?
    var capacity = 100
    var focusMinutes = 25, breakMinutes = 5
    var startPage = Page.home
    var directory = ""
    var reducedMotion = false
    var youtubePlaylist: Bool? = nil
    var solidGlass: Bool? = nil
    var quickIcons: Bool? = nil
    var shelfRevision: Int?
    var playerOnly: Bool { home == [.music] && quickIcons != true }

    mutating func applyHomePreset(_ tools: [Tool]) {
        home = tools
        size = [:]
        if tools == [.music] { quickIcons = false }
    }

    mutating func upgradeShelf() {
        guard shelfRevision == nil else { return }
        // Only move the shipped layouts. Respect later edits, even when they match an old preset.
        if home == [.music] || home == [.music, .focus]
            || (quickIcons == nil && home == [.music, .focus, .files])
        {
            home = [.music]
            quickIcons = false
        } else {
            quickIcons = quickIcons ?? true
        }
        shelfRevision = 1
    }

    var automaticMedia: Bool?
    var showSongBanner: Bool?
    var showPowerActivity: Bool?
}
enum Kind: String, Codable {
    case file = "File"
    case text = "Text"
    case link = "Link"
    case image = "Image"
    case color = "Color"
    case code = "Code"
}
struct Entry: Identifiable, Codable, Equatable {
    var id = UUID()
    var kind: Kind
    var value: String
    var image: Data? = nil
    var date = Date()
    var pinned = false
    var source = ""
    var tag = ""
    var file: URL? { kind == .file ? URL(fileURLWithPath: value) : nil }
    var link: URL? { kind == .link ? URL(string: value) : nil }
    var title: String {
        if kind == .file { return (value as NSString).lastPathComponent }
        if let link { return link.host ?? value }
        if kind == .image {
            return
                "Image · \(ByteCountFormatter.string(fromByteCount:Int64(image?.count ?? 0),countStyle:.file))"
        }
        return String(value.prefix(160)).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    var symbol: String {
        switch kind {
        case .image: "photo"
        case .file: "doc"
        case .link: "link"
        case .color: "paintpalette.fill"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .text: "text.alignleft"
        }
    }
    static func item(_ url: URL) -> Entry {
        Entry(
            kind: url.isFileURL ? .file : .link,
            value: url.isFileURL ? url.standardizedFileURL.path : url.absoluteString)
    }
    static func text(_ value: String) -> Entry {
        var kind = Kind.text
        if value.count < 10000, let url = URL(string: value),
            ["http", "https"].contains(url.scheme?.lowercased()), url.host != nil, !value.contains(" ")
        {
            kind = .link
        } else if value.range(of: "^#[a-fA-F0-9]{6}$", options: .regularExpression) != nil {
            kind = .color
        } else if value.contains("\n")
            && ["func ", "class ", "import ", "def ", "const ", "=>", "</", "{", "#!/"].contains(
                where: value.contains)
        {
            kind = .code
        }
        return Entry(kind: kind, value: value)
    }
    func matches(_ query: String) -> Bool {
        query.isEmpty
            || [value, source, tag, kind.rawValue].contains { $0.localizedCaseInsensitiveContains(query) }
    }
    func same(as other: Entry) -> Bool { kind == other.kind && value == other.value && image == other.image }
    var writer: NSPasteboardWriting {
        if let url = file ?? link { return url as NSURL }
        if let image, let ns = NSImage(data: image) { return ns }
        return value as NSString
    }
}
struct Tray: Identifiable, Codable {
    var id = UUID()
    var name = "File Tray"
    var items: [Entry] = []
    var color = 0
    var grid = true
    mutating func insert(_ entries: [Entry]) {
        for var entry in entries.reversed() {
            if let i = items.firstIndex(where: { $0.same(as: entry) }) { entry = items.remove(at: i) }
            items.insert(entry, at: 0)
        }
        items = items.filter(\.pinned) + items.filter { !$0.pinned }
    }
}
struct Note: Identifiable, Codable {
    var id = UUID()
    var text = ""
    var edited = Date()
    var pinned = false
    var title: String { text.split(separator: "\n").first.map { String($0.prefix(80)) } ?? "Untitled" }
}
struct Library: Codable {
    var trays = [Tray(), Tray(name: "Floating Tray", color: 1)]
    var notes = [Note()]
    var tasks: [TaskRow] = []
    var preferences = Preferences()
}
struct Notice: Equatable {
    var icon: String
    var text: String
    var level: Double? = nil
    var id = UUID()
}
// Keep the latest snapshot for synchronous termination while coalescing typing bursts.
final class Archive {
    let root: URL
    private let queue = DispatchQueue(label: "knotch.storage", qos: .utility)
    private var pending: DispatchWorkItem?
    private var latest: (() -> Void)?
    init(_ root: URL) { self.root = root }
    func load() throws -> Library {
        let url = root.appendingPathComponent("library.json")
        guard FileManager.default.fileExists(atPath: url.path) else { return Library() }
        let data = try JSONDecoder().decode(Library.self, from: Data(contentsOf: url))
        guard data.trays.count >= 2, !data.preferences.home.isEmpty else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return data
    }
    func save(_ library: Library, onError: @escaping (Error) -> Void) {
        pending?.cancel()
        let write = { [root] in
            do {
                try FileManager.default.createDirectory(
                    at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
                try JSONEncoder().encode(library).write(
                    to: root.appendingPathComponent("library.json"), options: .atomic)
            } catch { DispatchQueue.main.async { onError(error) } }
        }
        latest = write
        let job = DispatchWorkItem(block: write)
        pending = job
        queue.asyncAfter(deadline: .now() + 0.32, execute: job)
    }
    func flush() {
        pending?.cancel()
        queue.sync { latest?() }
        pending = nil
        latest = nil
    }
}

@MainActor final class Store: ObservableObject {
    static let shared: Store = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let legacy = base.appendingPathComponent("Rill")
        let current = base.appendingPathComponent("Mac Knotch")
        // Preserve existing files and bookmarks on upgrades without moving user data.
        let useLegacy =
            !FileManager.default.fileExists(atPath: current.appendingPathComponent("library.json").path)
            && FileManager.default.fileExists(atPath: legacy.appendingPathComponent("library.json").path)
        return Store(root: useLegacy ? legacy : current)
    }()
    let archive: Archive
    @Published var data: Library {
        didSet { if canSave { archive.save(data) { [weak self] e in self?.problem(e) } } }
    }
    @Published var clips: [Entry] = []
    @Published var notice: Notice?
    @Published private(set) var volumeNotice: Notice?
    private var volumeExpiry: DispatchWorkItem?
    @Published var busy = 0
    @Published var noticeError = ""
    @Published var currentNote: UUID?
    @Published var recording = false {
        didSet { if recording != oldValue { voiceStart = recording ? Date() : nil } }
    }
    @Published var screencasting = false {
        didSet { if screencasting != oldValue { screenStart = screencasting ? Date() : nil } }
    }
    var voiceStart: Date?
    var screenStart: Date?
    let screenRecorder = ScreenRecorder()
    @Published var awake = false
    @Published var editShelf = false
    @Published var destination: SectionName?
    @Published var trialUntil: Date?
    func tryActivity() {
        let expiry = Date().addingTimeInterval(6)
        trialUntil = expiry
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in
            if self?.trialUntil == expiry { self?.trialUntil = nil }
        }
    }
    @Published var shortcutError = ""
    var canSave = true
    lazy var clipboard = ClipService(store: self)
    lazy var files = FileService(store: self)
    let timer = FocusTimer()
    let player = Player()
    let system = SystemInfo()
    var prefs: Preferences {
        get { data.preferences }
        set { data.preferences = newValue }
    }
    var main: UUID { data.trays[0].id }
    var floating: UUID { data.trays[1].id }
    var noteIndex: Int { data.notes.firstIndex(where: { $0.id == currentNote }) ?? 0 }
    var note: Note { data.notes[noteIndex] }
    var route: (Tool) -> Void = { _ in }
    var openTray: (UUID) -> Void = { _ in }
    var closeTray: (UUID) -> Void = { _ in }
    var closePanel: (Tool) -> Void = { _ in }
    var sizeCommandCenter: (Bool) -> Void = { _ in }
    var previewActivity: () -> Void = {}
    var configChanged: () -> Void = {}
    var resetKeys: () -> Void = {}
    var showProblem: (String) -> Void = { _ in }

    init(root: URL) {
        archive = Archive(root)
        do { data = try archive.load() } catch {
            data = Library()
            canSave = false
            noticeError =
                "The library could not be read. Saving is paused to protect it. \(error.localizedDescription)"
        }
        if data.notes.isEmpty { data.notes = [Note()] }
        data.preferences.upgradeShelf()
        currentNote = data.notes[0].id
    }
    func tray(_ id: UUID) -> Tray { data.trays.first(where: { $0.id == id }) ?? data.trays[0] }
    func change(_ id: UUID, _ body: (inout Tray) -> Void) {
        guard let index = data.trays.firstIndex(where: { $0.id == id }) else { return }
        body(&data.trays[index])
    }
    func newTray() {
        let names = Set(data.trays.map { $0.name.lowercased() })
        var index = 2
        while names.contains("tray \(index)") { index += 1 }
        let tray = Tray(name: "Tray \(index)", color: data.trays.count % 5)
        data.trays.append(tray)
        openTray(tray.id)
    }
    func add(_ entries: [Entry], to id: UUID, reveal: Bool = false) {
        guard !entries.isEmpty else { return }
        change(id) { $0.insert(entries) }
        if reveal { openTray(id) }
    }
    func newNote(_ text: String = "") {
        let n = Note(text: text)
        data.notes.insert(n, at: 0)
        currentNote = n.id
        route(.notes)
    }
    func showVolume(_ value: Double, muted: Bool) {
        guard prefs.hud else { return }
        let level = muted ? 0 : max(0, min(1, value))
        let icon = level == 0 ? "speaker.slash.fill"
            : level < 0.34 ? "speaker.wave.1.fill"
            : level < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
        let label = muted ? "Muted" : "Volume \(Int((level * 100).rounded()))%"
        volumeNotice = Notice(icon: icon, text: label, level: level)
        volumeExpiry?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.dismissVolume() }
        volumeExpiry = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.95, execute: work)
    }
    func dismissVolume() {
        volumeExpiry?.cancel()
        volumeExpiry = nil
        volumeNotice = nil
    }
    func tell(_ icon: String, _ text: String) {
        let n = Notice(icon: icon, text: text)
        notice = n

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.3) { [weak self] in
            if self?.notice?.id == n.id { self?.notice = nil }
        }
    }
    func problem(_ error: Error) { showProblem(error.localizedDescription) }
    var reduce: Bool { prefs.reducedMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    var spring: Animation {
        reduce
            ? .linear(duration: 0.08)
            : .spring(response: 0.34 / prefs.speed, dampingFraction: 0.90, blendDuration: 0.12)
    }
    var quick: Animation {
        reduce ? .linear(duration: 0.08) : .spring(response: 0.26 / prefs.speed, dampingFraction: 0.88)
    }
    func copy(_ items: [Entry]) {
        guard !items.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        if pb.writeObjects(items.map(\.writer)) { tell("checkmark.circle.fill", "Copied") }
    }
    func copyText(_ value: String) { copy([Entry(kind: .text, value: value)]) }
}

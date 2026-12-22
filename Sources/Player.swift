import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

struct SongLine: Identifiable {
    let id = UUID()
    var time: Double
    var text: String
    static func parse(_ text: String) -> [SongLine] {
        text.components(separatedBy: .newlines).compactMap { line in
            guard line.first == "[", let end = line.firstIndex(of: "]") else { return nil }
            let pieces = line[line.index(after: line.startIndex)..<end].split(separator: ":")
            guard pieces.count == 2, let a = Double(pieces[0]), let b = Double(pieces[1]) else { return nil }
            return SongLine(time: a * 60 + b, text: String(line[line.index(after: end)...]))
        }.sorted { $0.time < $1.time }
    }
}
/// Playback position changes independently of track metadata. Only time displays subscribe.
@MainActor final class PlaybackClock: ObservableObject {
    @Published var seconds = 0.0
}

struct ProgressReader<Content: View>: View {
    @ObservedObject var clock: PlaybackClock
    @ViewBuilder var content: (Double) -> Content
    var body: some View { content(clock.seconds) }
}

@MainActor final class Player: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published var showQueue = false
    @Published var title = "Not playing"
    @Published var artist = "Choose a track"
    @Published var cover: NSImage?
    @Published var active = false {
        didSet { if oldValue != active { scheduleClock() } }
    }
    let clock = PlaybackClock()
    var progress: Double {
        get { clock.seconds }
        set {
            guard newValue.isFinite, newValue != clock.seconds else { return }
            clock.seconds = newValue
            if !lyrics.isEmpty { updateLyric() }
        }
    }
    @Published var duration = 0.0
    @Published var index = 0 { didSet { planShuffle() } }
    @Published var tracks: [URL] = [] {
        didSet {
            if shuffled && tracks.count > oldValue.count {
                shuffleOrder.append(contentsOf: (oldValue.count..<tracks.count).shuffled())
            }
            planShuffle()
        }
    }
    @Published var lyrics: [SongLine] = [] {
        didSet { updateLyric() }
    }
    @Published private(set) var currentLine = ""
    @Published var shuffled = false { didSet { planShuffle() } }
    private var shuffleOrder: [Int] = []
    private func planShuffle() {
        guard shuffled else { shuffleOrder = []; return }
        shuffleOrder.removeAll { $0 == index || !tracks.indices.contains($0) }
        if shuffleOrder.isEmpty {
            shuffleOrder = tracks.indices.filter { $0 != index }.shuffled()
        }
    }
    var upcomingIndices: [Int] {
        guard source == "Local" else { return [] }
        guard audio != nil && tracks.indices.contains(index) else { return Array(tracks.indices) }
        if looping { return [index] }
        if shuffled { return shuffleOrder }
        return Array(tracks.indices.dropFirst(index + 1))
    }
    @Published var looping = false
    @Published var source = "Auto" {
        didSet { if oldValue != source { scheduleClock() } }
    }
    @Published var application = "Now Playing"
    @Published var connection = "Waiting for playback"
    @Published var banner = false
    var audio: AVAudioPlayer?
    var timer: Timer?
    var autoEnabled = true
    var sample: PlaybackSample?
    var feed = MediaFeed()
    var failure: (String) -> Void = { _ in }
    var observers = [(NotificationCenter, NSObjectProtocol)]()
    var expiry: DispatchWorkItem?
    var clearJob: DispatchWorkItem?
    var lastFeed = Date.distantPast
    var lastCheck = Date.distantPast
    var manualTask: Process?
    private var monitoring = false
    private var transportRequest = 0
    private var inFlight: Bool?
    private var desired: Bool?
    private var transportTimeout: DispatchWorkItem?

    private func cancelTransport() {
        transportRequest += 1
        transportTimeout?.cancel()
        transportTimeout = nil
        desired = nil
        inFlight = nil
    }

    func transportExpired() {
        guard inFlight != nil else { return }
        let unconfirmed = desired != active
        cancelTransport()
        if unconfirmed {
            connection = "Playback change unconfirmed"
            failure("The player didn’t confirm the change. Check playback or reconnect in Live Activities.")
        }
    }

    private func confirmTransport(changedTrack: Bool) {
        guard let target = inFlight else { return }
        let next = desired
        if changedTrack {
            cancelTransport()
            return
        }
        guard target == active else { return }
        cancelTransport()
        if let next, next != active { toggle() }
    }
    private func updateLyric() {
        let now = progress
        var low = 0
        var high = lyrics.count
        while low < high {
            let mid = (low + high) / 2
            if lyrics[mid].time <= now { low = mid + 1 } else { high = mid }
        }
        let line = low > 0 ? lyrics[low - 1].text : ""
        if line != currentLine { currentLine = line }
    }
    var visible: Bool { active }
    var manual: Bool { source == "Music" || source == "Spotify" }

    func start(automatic: Bool) {
        stop()
        autoEnabled = automatic
        feed.received = { [weak self] value in
            guard let self, self.source == "Auto" else { return }
            self.lastFeed = Date()
            if let value {
                self.apply(value)
            } else if self.sample == nil {
                self.connection = "Listening for playback"
            } else {
                self.lost()
            }
        }
        feed.problem = { [weak self] message in
            guard let self else { return }
            if !self.feed.live { self.lost() }
            self.connection = message
        }
        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.didWakeNotification) { [weak self] _ in self?.reconnect() }
        observe(workspace, NSWorkspace.didTerminateApplicationNotification) { [weak self] n in
            guard let self,
                let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                let id = app.bundleIdentifier, id == self.sample?.bundle
            else { return }
            self.lost()
        }
        for (key, id) in [
            ("com.apple.Music.playerInfo", "com.apple.Music"),
            ("com.spotify.client.PlaybackStateChanged", "com.spotify.client"),
        ] {
            observe(DistributedNotificationCenter.default(), Notification.Name(key)) { [weak self] n in
                guard let self, self.source == "Auto", let values = n.userInfo else { return }
                let incoming = PlaybackSample.notification(values, bundle: id)
                let before = self.lastFeed
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                    guard let self, self.source == "Auto", self.lastFeed == before else { return }
                    guard var item = incoming else {
                        if self.sample?.bundle == id, values["Player State"] as? String == "Stopped" {
                            self.lost()
                        }
                        return
                    }
                    if !item.playing && self.sample?.bundle != id { return }
                    if self.sample?.identity == item.identity, self.active == item.playing,
                        Date().timeIntervalSince(self.lastFeed) < 1.5
                    {
                        return
                    }
                    if self.sample?.identity == item.identity, item.elapsed == 0 {
                        item.elapsed = self.progress
                        item.measured = Date()
                    }
                    self.apply(item)
                }
            }
        }
        select(automatic ? "Auto" : "Local")
        monitoring = true
        scheduleClock()
    }

    private func scheduleClock() {
        guard monitoring else { return }
        // Auto is event driven. Manual players still need a slow poll to detect resume.
        let interval = active ? 0.30 : (manual ? 2.10 : 0)
        if timer?.isValid == true && timer?.timeInterval == interval { return }
        timer?.invalidate()
        timer = nil
        guard interval > 0 else { return }
        let tick = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        tick.tolerance = interval * 0.2
        RunLoop.main.add(tick, forMode: .common)
        timer = tick
    }
    private func observe(
        _ center: NotificationCenter, _ name: Notification.Name,
        _ block: @escaping @MainActor (Notification) -> Void
    ) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { n in
            MainActor.assumeIsolated { block(n) }
        }
        observers.append((center, token))
    }
    func stop() {
        monitoring = false
        timer?.invalidate()
        timer = nil
        feed.stop()
        for (center, token) in observers { center.removeObserver(token) }
        observers.removeAll()
        cancelPending()
        audio?.stop()
    }
    func cancelPending() {
        cancelTransport()
        expiry?.cancel()
        clearJob?.cancel()
        clearJob = nil
        if let task = manualTask, task.isRunning { task.terminate() }
        manualTask = nil
    }
    func reconnect() {
        guard source == "Auto", autoEnabled else { return }
        connection = "Connecting to Now Playing…"
        feed.start()
    }
    func setAutomatic(_ enabled: Bool) {
        autoEnabled = enabled
        select(enabled ? "Auto" : "Local")
    }
    func tick(now: Date = Date()) {
        if source == "Local" {
            if let audio, audio.isPlaying { progress = audio.currentTime }
            return
        }
        if active, let sample {
            let value = sample.position(at: now)
            if abs(value - progress) > 0.05 { progress = value }
        }
        if manual, let task = manualTask, now.timeIntervalSince(lastCheck) > 25 {
            if task.isRunning { task.terminate() }
            manualTask = nil
            connection = "Player timed out. Reconnect with Auto."
            lastCheck = now.addingTimeInterval(12)
        }
        if manual && now.timeIntervalSince(lastCheck) > 2 && manualTask == nil { pollManual() }
    }
    func changed() {
        expiry?.cancel()
        banner = true
        let job = DispatchWorkItem { [weak self] in self?.banner = false }
        expiry = job
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2, execute: job)
    }
    func hideSongBanner() {
        expiry?.cancel()
        banner = false
    }
    func lost() {
        if clearJob != nil { return }
        // Some players briefly report an empty item between tracks.
        let job = DispatchWorkItem { [weak self] in
            guard let self, self.source != "Local" else { return }
            self.clearJob = nil
            self.clear()
            if self.source == "Auto" && self.feed.live { self.connection = "Listening for playback" }
        }
        clearJob = job
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65, execute: job)
    }
    func clear() {
        cancelTransport()
        expiry?.cancel()
        sample = nil
        title = "Not playing"
        artist = source == "Local" ? "Choose a track" : "Start music in a player or browser"
        application = manual ? source : source == "Local" ? "Local audio" : "Now Playing"
        active = false
        banner = false
        progress = 0
        duration = 0
        cover = nil
        lyrics = []
    }
    func apply(_ value: PlaybackSample, now: Date = Date()) {
        guard source != "Local" else { return }
        clearJob?.cancel()
        clearJob = nil
        let hadTrack = sample != nil
        let different = sample?.identity != value.identity
        let newImage = different || sample?.image !== value.image
        let wasPlaying = active
        if !different && sample?.queuePosition != value.queuePosition { objectWillChange.send() }
        sample = value
        if different {
            let app = NSRunningApplication.runningApplications(withBundleIdentifier: value.bundle).first
            application =
                app?.localizedName
                ?? ([
                    "com.apple.Music": "Music", "com.spotify.client": "Spotify", "com.apple.Safari": "Safari",
                    "com.brave.Browser": "Brave", "com.google.Chrome": "Chrome",
                ][value.bundle] ?? "Now Playing")
            title = value.title
            artist = value.artist.isEmpty ? application : value.artist
            if value.image == nil { cover = app?.icon }
            if !lyrics.isEmpty { lyrics = [] }
        }
        if newImage, let image = value.image { cover = NSImage(cgImage: image, size: .zero) }
        if active != value.playing { active = value.playing }
        if duration != value.duration { duration = value.duration }
        progress = value.position(at: now)
        let status = (active ? "Playing · " : "Paused · ") + application
        if status != connection { connection = status }
        if active {
            if different || !wasPlaying { changed() }
        } else if wasPlaying {
            hideSongBanner()
        }
        confirmTransport(changedTrack: hadTrack && different)
    }
    func choose() {
        let p = NSOpenPanel()
        p.allowedContentTypes = [.audio]
        p.allowsMultipleSelection = true
        NSApp.activate(ignoringOtherApps: true)
        guard p.runModal() == .OK else { return }
        enqueue(p.urls)
    }
    func enqueue(_ urls: [URL]) {
        let newIndex = tracks.count
        tracks += urls
        if !active || source != "Local" { play(newIndex) }
    }
    func play(_ i: Int) {
        guard tracks.indices.contains(i) else { return }
        do {
            let url = tracks[i]
            let player = try AVAudioPlayer(contentsOf: url)
            if source != "Local" { select("Local") }
            audio?.stop()
            audio = player
            source = "Local"
            index = i
            player.delegate = self
            guard player.play() else { throw KnotchError.message("Playback could not start.") }
            title = url.deletingPathExtension().lastPathComponent
            artist = "Local audio"
            duration = player.duration
            progress = 0
            cover = nil
            active = true
            application = "Local audio"
            connection = "Playing · Local audio"
            let lrc = url.deletingPathExtension().appendingPathExtension("lrc")
            lyrics = (try? String(contentsOf: lrc, encoding: .utf8)).map(SongLine.parse) ?? []
            changed()
            Task {
                guard let meta = try? await AVURLAsset(url: url).load(.commonMetadata) else { return }
                for item in meta {
                    let key = item.commonKey
                    if key == .commonKeyArtwork, let data = try? await item.load(.dataValue), audio === player
                    {
                        cover = NSImage(data: data)
                    }
                    if key == .commonKeyArtist, let name = try? await item.load(.stringValue),
                        audio === player
                    {
                        artist = name
                    }
                    if key == .commonKeyTitle, let name = try? await item.load(.stringValue), audio === player
                    {
                        title = name
                    }
                }
            }
        } catch { failure(error.localizedDescription) }
    }
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        guard player === audio else { return }
        if looping {
            play(index)
        } else if index + 1 < tracks.count || shuffled {
            skip(1)
        } else {
            active = false
            progress = 0
            audio?.currentTime = 0
            if autoEnabled {
                select("Auto")
            } else {
                hideSongBanner()
                connection = "Local queue finished"
            }
        }
    }
    func toggle() {
        // Serialize transport until the player reports the actual state.
        if source == "Auto" || manual {
            if let wanted = desired {
                desired = !wanted
                return
            }
            inFlight = !active
            desired = !active
            transportRequest += 1
            let id = transportRequest
            let timeout = DispatchWorkItem { [weak self] in
                guard self?.transportRequest == id else { return }
                self?.transportExpired()
            }
            transportTimeout = timeout
            DispatchQueue.main.asyncAfter(deadline: .now() + (manual ? 5 : 2.5), execute: timeout)
        }
        if source == "Auto" {
            if !feed.live && monitoring { reconnect() }
            // The stream is independent of transport. Reconnecting must not eat a click.
            let request = transportRequest
            let identity = sample?.identity
            let wasPlaying = active
            func matches(_ player: Player) -> Bool {
                player.transportRequest == request && player.source == "Auto"
                    && player.sample?.identity == identity && player.active == wasPlaying
            }
            // Prefer explicit play (0) or pause (1). Some players only advertise
            // toggle (2), and some browsers publish no command list at all.
            let direct = wasPlaying ? 1 : 0
            let commands = sample?.enabledCommands ?? []
            let toggleFirst = commands.contains(2) && !commands.contains(direct)
            let primary = toggleFirst ? 2 : direct
            let alternate = toggleFirst ? direct : 2
            feed.send(["send", "--force", String(primary)]) { [weak self] accepted in
                guard !accepted, let self, matches(self) else { return }
                guard self.desired != self.active else {
                    self.cancelTransport()
                    return
                }
                self.feed.send(["send", "--force", String(alternate)]) { [weak self] retried in
                    guard !retried, let self, matches(self) else { return }
                    let needed = self.desired != self.active
                    self.cancelTransport()
                    guard needed else { return }
                    self.connection = "Playback control unavailable"
                    self.failure("Start playback in a supported app or choose a player in Media & tools.")
                }
            }
            return
        }
        if manual {
            pollManual(active ? "pause()" : "play()")
            return
        }
        guard let audio else {
            if tracks.indices.contains(index) { play(index) } else { choose() }
            return
        }
        if audio.isPlaying {
            audio.pause()
        } else if !audio.play() {
            failure("Couldn’t resume this audio file.")
            return
        }
        active = audio.isPlaying
        connection = active ? "Playing · Local audio" : "Paused · Local audio"
        if active { changed() } else { hideSongBanner() }
    }
    func skip(_ direction: Int) {
        if source == "Auto" {
            feed.send(["send", direction > 0 ? "4" : "5"])
            return
        }
        if manual {
            pollManual(direction > 0 ? "nextTrack()" : "previousTrack()")
            return
        }
        guard !tracks.isEmpty else {
            choose()
            return
        }
        play(shuffled ? (shuffleOrder.first ?? index) : (index + direction + tracks.count) % tracks.count)
    }
    func seek(_ seconds: Double) {
        guard seconds.isFinite, duration > 0 else { return }
        progress = min(duration, max(0, seconds))
        if source == "Local" {
            audio?.currentTime = progress
            return
        }
        sample?.elapsed = progress
        sample?.measured = Date()
        if manual {
            pollManual("playerPosition = \(progress)")
        } else {
            feed.send(["seek", String(Int(progress * 1_000_000))])
        }
    }
    func select(_ name: String) {
        guard ["Auto", "Local", "Music", "Spotify"].contains(name) else { return }
        cancelPending()
        feed.stop()
        audio?.stop()
        audio = nil
        source = name
        clear()
        if name == "Auto" {
            reconnect()
        } else if manual {
            pollManual()
        } else {
            connection = "Local audio only"
        }
    }

    // Explicit player selection is optional. Keep Automation work outside the
    // main run loop so a slow player cannot block Quit or freeze the notch.
    func pollManual(_ command: String = "") {
        guard manual else { return }
        if let task = manualTask, task.isRunning {
            if command.isEmpty { return }
            task.terminate()
            manualTask = nil
        }
        lastCheck = Date()
        let target = source
        let id = target == "Music" ? "com.apple.Music" : "com.spotify.client"
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty else {
            cancelTransport()
            if sample != nil { clear() }
            let status = "Open " + target + " to begin"
            if connection != status { connection = status }
            if artist != status { artist = status }
            return
        }
        let action = command.isEmpty ? "" : "a." + command
        let js = """
            const a=Application("\(id)");
            if (a.running()) {
               \(action)
               const t=a.currentTrack();
               JSON.stringify([t.name(), t.artist(), a.playerPosition(), t.duration(), a.playerState()]);
            }
            """
        let p = Process()
        let pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-l", "JavaScript", "-e", js]
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        manualTask = p
        do { try p.run() } catch {
            manualTask = nil
            cancelTransport()
            connection = "Automation unavailable"
            return
        }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let bytes = pipe.fileHandleForReading.readDataToEndOfFile()
            DispatchQueue.main.async { [weak self] in
                guard let self, self.manualTask === p, self.source == target else { return }
                self.manualTask = nil
                guard let fields = try? JSONSerialization.jsonObject(with: bytes) as? [Any],
                    fields.count == 5, let name = fields[0] as? String
                else {
                    self.cancelTransport()
                    self.connection = "Play a track and allow Automation"
                    self.lost()
                    return
                }
                let duration = (fields[3] as? NSNumber)?.doubleValue ?? 0
                self.apply(
                    PlaybackSample(
                        bundle: id, title: name, artist: fields[1] as? String ?? "",
                        playing: fields[4] as? String == "playing",
                        duration: duration / (target == "Spotify" ? 1000 : 1),
                        elapsed: (fields[2] as? NSNumber)?.doubleValue ?? 0, measured: Date()))
            }
        }
    }
}

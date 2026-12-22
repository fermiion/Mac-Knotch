import AppKit
import ImageIO

/// All positions inside the app are seconds. A stream frame is a complete
/// snapshot, so losing a notification cannot desynchronize later frames.
struct PlaybackSample {
    var bundle: String
    var title: String
    var artist: String
    var playing: Bool
    var duration: Double
    var elapsed: Double
    var measured: Date
    var rate: Double = 1
    var image: CGImage?
    var enabledCommands: Set<Int> = []
    struct QueuePosition: Equatable {
        let index: Int
        let count: Int
    }
    var queuePosition: QueuePosition?
    var identity: String { bundle + "\u{1f}" + title + "\u{1f}" + artist }
    func position(at now: Date) -> Double {
        let age = max(0, now.timeIntervalSince(measured))
        let seconds = elapsed + (playing ? age * rate : 0)
        return min(duration > 0 ? duration : 31_536_000, max(0, seconds))
    }
    static func decode(_ values: [String: Any], now: Date = Date(), cachedImage: CGImage? = nil) -> Self? {
        guard let playing = (values["playing"] as? NSNumber)?.boolValue else { return nil }
        let title = (values["title"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }
        let bundle =
            (values["parentApplicationBundleIdentifier"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            ?? values["bundleIdentifier"] as? String ?? ""
        if bundle == "local.macknotch.desktop" { return nil }
        func seconds(_ key: String) -> Double {
            max(0, ((values[key] as? NSNumber)?.doubleValue ?? 0) / 1_000_000)
        }
        let stamp = seconds("timestampEpochMicros")
        let timestamp = Date(timeIntervalSince1970: stamp)
        let rate = (values["playbackRate"] as? NSNumber)?.doubleValue ?? 1
        var item = Self(
            bundle: bundle, title: String(title.prefix(2048)),
            artist: String((values["artist"] as? String ?? "").prefix(1024)),
            playing: playing, duration: min(31_536_000, seconds("durationMicros")),
            elapsed: min(31_536_000, seconds("elapsedTimeMicros")),
            measured: abs(now.timeIntervalSince(timestamp)) < 86400 && values["elapsedTimeMicros"] != nil
                ? timestamp : now,
            rate: rate > 0 && rate <= 16 ? rate : 1)
        if let index = values["queueIndex"] as? Int, let count = values["totalQueueCount"] as? Int,
            count > 0, index >= 0, index < count {
            item.queuePosition = QueuePosition(index: index, count: count)
        }
        if let commands = values["supportedCommands"] as? [[String: Any]] {
            item.enabledCommands = Set(
                commands.compactMap { command -> Int? in
                    guard (command["enabled"] as? NSNumber)?.boolValue == true else { return nil }
                    return (command["id"] as? NSNumber)?.intValue
                })
        }
        if let cachedImage {
            item.image = cachedImage
        } else if let base64 = values["artworkData"] as? String, base64.utf8.count < 16_000_000,
            let bytes = Data(base64Encoded: base64),
            let src = CGImageSourceCreateWithData(bytes as CFData, nil)
        {
            item.image = CGImageSourceCreateThumbnailAtIndex(
                src, 0,
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: 850,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceShouldCacheImmediately: true,
                ] as CFDictionary)
        }
        return item
    }
    static func notification(_ values: [AnyHashable: Any], bundle: String, now: Date = Date()) -> Self? {
        guard let state = values["Player State"] as? String, let name = values["Name"] as? String,
            !name.isEmpty
        else { return nil }
        let total =
            (values["Duration"] as? NSNumber)?.doubleValue ?? (values["Total Time"] as? NSNumber)?.doubleValue
            ?? 0
        return Self(
            bundle: bundle, title: name, artist: values["Artist"] as? String ?? "",
            playing: state.lowercased() == "playing", duration: min(31_536_000, max(0, total / 1000)),
            elapsed: max(0, (values["Playback Position"] as? NSNumber)?.doubleValue ?? 0), measured: now)
    }
}

/// Read a JSON line even when a cover image spans many pipe reads.
struct PlaybackLines {
    private var line = Data()
    private var dropping = false
    // Repeated full snapshots often carry identical artwork. Keep at most one small source.
    private var lastArt: String?
    private var lastImage: CGImage?
    mutating func push(_ bytes: Data, receive: (PlaybackSample?) -> Void) {
        var start = bytes.startIndex
        while start < bytes.endIndex {
            let end = bytes[start...].firstIndex(of: 10) ?? bytes.endIndex
            if !dropping {
                if line.count + (end - start) > 20_000_000 {
                    dropping = true
                    line.removeAll()
                } else {
                    line.append(bytes[start..<end])
                }
            }
            if end == bytes.endIndex { return }
            if !dropping, let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                object["type"] as? String == "data", let payload = object["payload"] as? [String: Any],
                object["diff"] as? Bool != true
            {
                let art = payload["artworkData"] as? String
                let item = PlaybackSample.decode(payload, cachedImage: art == lastArt ? lastImage : nil)
                if let art, art.utf8.count <= 3_000_000, let image = item?.image {
                    lastArt = art
                    lastImage = image
                } else {
                    lastArt = nil
                    lastImage = nil
                }
                receive(item)
            }
            dropping = false
            line.removeAll(keepingCapacity: line.count < 512_000)
            start = bytes.index(after: end)
        }
    }
}

@MainActor final class MediaFeed {
    private var channel: Process?
    #if VERIFY
        var streamFixture: Process?
        var commandFixture: (([String], @escaping (Bool) -> Void) -> Void)?
    #endif
    private var startupWatch: DispatchWorkItem?
    private var retry: DispatchWorkItem?
    private var failures = 0
    private var generation = 0
    var received: (PlaybackSample?) -> Void = { _ in }
    var problem: (String) -> Void = { _ in }
    var live: Bool { channel?.isRunning == true }
    static func command(_ args: [String], app: URL = Bundle.main.bundleURL) -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        let contents = app.appendingPathComponent("Contents")
        process.arguments =
            [
                contents.appendingPathComponent("Resources/mediaremote-adapter.pl").path,
                contents.appendingPathComponent("Frameworks/MediaRemoteAdapter.framework").path,
            ] + args
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        return process
    }
    func start() {
        stop()
        failures = 0
        connect()
    }
    func stop() {
        generation += 1
        startupWatch?.cancel()
        startupWatch = nil
        retry?.cancel()
        retry = nil
        if let channel, channel.isRunning { channel.terminate() }
        channel = nil
    }
    private func connect() {
        generation += 1
        let token = generation
        let request = Self.command(["stream", "--no-diff", "--micros", "--debounce=85"])
        #if VERIFY
            let process = streamFixture ?? request
        #else
            let process = request
        #endif
        let pipe = Pipe()
        process.standardOutput = pipe
        do { try process.run() } catch {
            ended(token)
            return
        }
        channel = process
        // A working feed sends an initial frame even when playback is idle.
        let watch = DispatchWorkItem { [weak self] in
            guard let self, token == self.generation, let channel = self.channel, channel.isRunning else {
                return
            }
            channel.terminate()
        }
        startupWatch = watch
        DispatchQueue.main.asyncAfter(deadline: .now() + 12, execute: watch)
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let handle = pipe.fileHandleForReading
            defer { try? handle.close() }
            var reader = PlaybackLines()
            while true {
                let bytes = handle.availableData
                guard !bytes.isEmpty else { break }
                autoreleasepool {
                    reader.push(bytes) { sample in
                        DispatchQueue.main.async { [weak self] in
                            guard let self, self.generation == token else { return }
                            self.startupWatch?.cancel()
                            self.startupWatch = nil
                            if sample != nil { self.failures = 0 }
                            self.received(sample)
                        }
                    }
                }
            }
            DispatchQueue.main.async { [weak self] in self?.ended(token) }
        }
    }
    private func ended(_ token: Int) {
        guard generation == token else { return }
        if let channel, channel.isRunning { channel.terminate() }
        channel = nil
        startupWatch?.cancel()
        failures += 1
        problem("Playback connection interrupted. Retrying…")
        let task = DispatchWorkItem { [weak self] in
            guard let self, self.generation == token else { return }
            self.connect()
        }
        retry = task
        DispatchQueue.main.asyncAfter(
            deadline: .now() + min(60, pow(2, Double(min(failures, 6)))), execute: task)
    }
    func send(_ args: [String], completion: ((Bool) -> Void)? = nil) {
        let token = generation
        let finish: (Bool) -> Void = { [weak self] accepted in
            guard let self, self.generation == token else { return }
            if let completion {
                completion(accepted)
            } else if !accepted {
                self.problem("This player didn’t accept the control.")
            }
        }
        #if VERIFY
            if let commandFixture {
                commandFixture(args, finish)
                return
            }
        #endif
        let process = Self.command(args)
        process.terminationHandler = { p in
            let accepted = p.terminationReason == .exit && p.terminationStatus == 0
            DispatchQueue.main.async { finish(accepted) }
        }
        do { try process.run() } catch { finish(false) }
    }
}

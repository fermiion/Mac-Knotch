import AppKit
import SwiftUI

struct SharedQueue: Decodable {
    struct Song: Decodable, Equatable {
        let title: String
        let artist: String
        let current: Bool
    }
    let bundle: String
    let songs: [Song]

    static func titleMatches(_ a: String, _ b: String) -> Bool {
        func clean(_ text: String) -> String {
            text.replacingOccurrences(of: #"^\(\d+\)\s+|\s+- YouTube( Music)?$"#,
                with: "", options: .regularExpression)
                .split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased()
        }
        return !a.isEmpty && clean(a) == clean(b)
    }

    func upcoming(for track: PlaybackSample) -> [Song] {
        guard bundle == track.bundle else { return [] }
        let marked = songs.indices.filter { songs[$0].current }
        let matches = (marked.isEmpty ? Array(songs.indices) : marked).filter { i in
            let song = songs[i]
            return Self.titleMatches(song.title, track.title) && (song.artist.isEmpty || track.artist.isEmpty
                || song.artist.localizedCaseInsensitiveCompare(track.artist) == .orderedSame)
        }
        guard matches.count == 1, let position = matches.first else { return [] }
        return Array(songs.dropFirst(position + 1).prefix { !$0.title.isEmpty && !$0.current })
    }

    @MainActor static func read(for track: PlaybackSample) async -> [Song] {
        let process = MediaFeed.command(["queue"])
        if let index = track.queuePosition?.index, index > 0 {
            var environment = process.environment ?? ProcessInfo.processInfo.environment
            environment["KNOTCH_QUEUE_START"] = String(index)
            process.environment = environment
        }
        return await Task.detached(priority: .userInitiated) {
            let pipe = Pipe()
            process.standardOutput = pipe
            do { try process.run() } catch { return [] }
            let timeout = DispatchWorkItem { if process.isRunning { process.terminate() } }
            DispatchQueue.global().asyncAfter(deadline: .now() + 3, execute: timeout)
            defer { timeout.cancel() }
            let bytes = pipe.fileHandleForReading.readDataToEndOfFile()
            guard let queue = try? JSONDecoder().decode(Self.self, from: bytes) else { return [] }
            return queue.upcoming(for: track)
        }.value
    }
}

struct UpNext: View {
    @EnvironmentObject private var store: Store
    @ObservedObject var player: Player
    var readQueue: @MainActor (PlaybackSample) async -> [SharedQueue.Song] = SharedQueue.read
    var hasAccess: (String) -> Bool = { YouTubePlaylist.authorized(for: $0) }
    var requestAccess: @MainActor (String) -> Void = YouTubePlaylist.requestAccess
    private var playlistEnabled: Bool { store.prefs.youtubePlaylist == true }
    private func supportsPlaylist(_ track: PlaybackSample) -> Bool {
        YouTubePlaylist.supports(bundle: track.bundle, name: player.application)
    }
    @LocalState private var songs: [SharedQueue.Song] = []
    @LocalState private var needsAccess = false
    @LocalState private var isPlaylist = false
    @LocalState private var loadedID: String?
    @LocalState private var refresh = 0
    private var key: String {
        let position = player.sample?.queuePosition
        return (player.sample?.identity ?? player.source)
            + "|\(position?.index ?? -1)|\(position?.count ?? -1)|\(refresh)|\(playlistEnabled)"
    }

    var body: some View {
        VStack(spacing: 3) {
            HStack(spacing: 6) {
                Text("Up Next").font(.system(size: 12, weight: .semibold))
                Spacer()
                Text(isPlaylist && loadedID == key ? "YouTube" : player.application).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                if player.source == "Local" || player.sample == nil {
                    Glyph("plus", "Add audio files", size: 23) { player.choose() }
                } else {
                    Glyph("arrow.clockwise", "Refresh queue", size: 23) { refresh += 1 }
                        .disabled(loadedID != key)
                }
            }
            Divider()
            Group {
                if player.source == "Local" {
                    let upcoming = player.upcomingIndices
                    if upcoming.isEmpty {
                        Text("Add audio files to play next.")
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 0) {
                                ForEach(upcoming, id: \.self) { i in
                                    Button { player.play(i) } label: {
                                        row(player.tracks[i].deletingPathExtension().lastPathComponent,
                                            artist: player.looping ? "Repeat" : "")
                                    }.buttonStyle(Press())
                                }
                            }
                        }
                    }
                } else if let track = player.sample {
                    if loadedID != key {
                        ProgressView().controlSize(.small)
                    } else if songs.isEmpty {
                        VStack(spacing: 4) {
                            if supportsPlaylist(track) && (!playlistEnabled || needsAccess) {
                                Text(playlistEnabled ? "Enable Mac Knotch in Accessibility."
                                                     : "Allow Mac Knotch to read YouTube playlist links.")
                                    .font(.caption).multilineTextAlignment(.center)
                                Button {
                                    if !playlistEnabled { store.prefs.youtubePlaylist = true }
                                    requestAccess(track.bundle)
                                    if hasAccess(track.bundle) { refresh += 1 }
                                } label: {
                                    Label(playlistEnabled ? "Open Accessibility Settings" : "Read YouTube playlist",
                                          systemImage: playlistEnabled ? "gearshape" : "music.note.list")
                                        .fontWeight(.medium).foregroundStyle(.white)
                                        .frame(maxWidth: .infinity, minHeight: 30)
                                        .background(.white.opacity(0.12), in: Capsule())
                                        .contentShape(Rectangle())
                                }.buttonStyle(Press())
                            } else {
                                if supportsPlaylist(track) {
                                    Text("No next title found. Show the playlist and refresh.").font(.caption)
                                } else if let position = track.queuePosition {
                                    Text("Track \(position.index + 1) of \(position.count) · Titles unavailable")
                                } else {
                                    Text("No upcoming tracks shared.")
                                }
                                if let app = NSRunningApplication.runningApplications(withBundleIdentifier: track.bundle).first {
                                    Button("Open \(player.application)") { app.activate() }
                                        .buttonStyle(.plain).foregroundStyle(.white)
                                }
                            }
                        }
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 0) {
                                ForEach(songs.indices, id: \.self) { i in
                                    row(songs[i].title, artist: songs[i].artist)
                                }
                            }
                        }.id(key)
                    }
                } else {
                    Text("Start playback or add audio files.")
                }
            }
            .font(.system(size: 12)).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .task(id: key) {
            guard player.source != "Local", let track = player.sample else {
                isPlaylist = false
                songs = []
                loadedID = nil
                return
            }
            let request = key
            // Skip short-lived requests during rapid track changes or a quick toggle.
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
            var result = await readQueue(track)
            guard !Task.isCancelled, key == request else { return }
            let needsPlaylist = result.isEmpty && playlistEnabled && supportsPlaylist(track)
            let denied = needsPlaylist && !hasAccess(track.bundle)
            if needsPlaylist, !denied,
               let app = NSRunningApplication.runningApplications(withBundleIdentifier: track.bundle).first {
                result = await YouTubePlaylist.read(pid: app.processIdentifier, track: track.title)
            }
            guard !Task.isCancelled, key == request else { return }
            needsAccess = denied
            isPlaylist = needsPlaylist && !result.isEmpty
            songs = result
            loadedID = request
            // The notch is nonactivating and may never receive an app activation event.
            // Recheck only while this request is visible, without prompting again.
            if denied {
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(1)) } catch { return }
                    guard !Task.isCancelled, key == request else { return }
                    if hasAccess(track.bundle) {
                        refresh += 1
                        return
                    }
                }
            }
        }
    }

    private func row(_ title: String, artist: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "music.note").font(.caption)
            Text(title).fontWeight(.medium).foregroundStyle(.white).layoutPriority(1)
            Spacer(minLength: 0)
            Text(artist).font(.caption)
        }
        .lineLimit(1)
        .containerRelativeFrame(.vertical, count: 3, spacing: 0)
        .contentShape(Rectangle())
    }
}

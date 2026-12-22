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

    func upcoming(for track: PlaybackSample) -> [Song] {
        guard bundle == track.bundle else { return [] }
        let position = songs.firstIndex(where: { $0.current }) ?? 0
        guard songs.indices.contains(position),
              songs[position].title.localizedCaseInsensitiveCompare(track.title) == .orderedSame
        else { return [] }
        let artist = songs[position].artist
        if !artist.isEmpty && !track.artist.isEmpty && artist.localizedCaseInsensitiveCompare(track.artist) != .orderedSame {
            return []
        }
        return songs.dropFirst(position + 1).filter { !$0.title.isEmpty && !$0.current }
    }

    @MainActor static func read(for track: PlaybackSample) async -> [Song] {
        let process = MediaFeed.command(["queue"])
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
    @ObservedObject var player: Player
    @LocalState private var songs: [SharedQueue.Song] = []
    @LocalState private var loadedID: String?
    @LocalState private var refresh = 0
    private var key: String {
        let position = player.sample?.queuePosition
        return (player.sample?.identity ?? player.source)
            + "|\(position?.index ?? -1)|\(position?.count ?? -1)|\(refresh)"
    }

    var body: some View {
        VStack(spacing: 3) {
            HStack(spacing: 6) {
                Text("Up Next").font(.system(size: 12, weight: .semibold))
                Spacer()
                Text(player.application).font(.caption).foregroundStyle(.secondary).lineLimit(1)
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
                            if let position = track.queuePosition {
                                Text("Track \(position.index + 1) of \(position.count) · Titles unavailable")
                            } else {
                                Text("No upcoming tracks shared.")
                            }
                            if let app = NSRunningApplication.runningApplications(withBundleIdentifier: track.bundle).first {
                                Button("Open \(player.application)") { app.activate() }
                                    .buttonStyle(.plain).foregroundStyle(.white)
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
                songs = []
                loadedID = nil
                return
            }
            let request = key
            // Skip short-lived requests during rapid track changes or a quick toggle.
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
            let result = await SharedQueue.read(for: track)
            guard !Task.isCancelled, key == request else { return }
            songs = result
            loadedID = request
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

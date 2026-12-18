import AppKit
import SwiftUI

@MainActor final class ScreenRecorder {
    var process: Process?
    private var onFinish: ((Bool) -> Void)?
    private var stopping = false

    func finishForQuit(_ reply: @escaping (Bool) -> Void, timeout: Double = 10) {
        guard let current = process else {
            reply(true)
            return
        }
        onFinish = reply
        stop()
        DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { [weak self] in
            guard let self, self.process === current, let callback = self.onFinish else { return }
            self.onFinish = nil
            self.stopping = false
            callback(false)
        }
    }
    private func stop() {
        guard !stopping, let process, process.isRunning else { return }
        stopping = true
        process.interrupt()
    }
    func finished(_ s: Store, path: URL) {
        process = nil
        stopping = false
        s.files.release(path)
        let reply = onFinish
        onFinish = nil
        s.screencasting = false
        if let size = (try? path.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, size > 0 {
            s.add([.item(path)], to: s.main, reveal: reply == nil)
        }
        reply?(true)
    }
    func toggle(_ s: Store) {
        if process != nil {
            stop()
            return
        }
        do {
            let path = try s.files.generated("Screen Recording.mov")
            let command = Process()
            command.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            command.arguments = ["-i", "-v", "-k", "-d", path.path]
            command.terminationHandler = { [weak self, weak s] _ in
                DispatchQueue.main.async {
                    guard let self, let s else { return }
                    self.finished(s, path: path)
                }
            }
            do { try command.run() } catch {
                s.files.release(path)
                throw error
            }
            process = command
            s.screencasting = true
        } catch { s.problem(error) }
    }
}
struct TaskRow: Identifiable, Codable, Equatable {
    var id = UUID()
    var text: String
    var completed = false
}
struct TaskPanel: View {
    @EnvironmentObject var s: Store
    @LocalState var draft = ""
    @FocusState var focusing: Bool
    func insert() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        s.data.tasks.insert(TaskRow(text: text), at: 0)
        draft = ""
        focusing = true
    }
    var body: some View {
        VStack(spacing: 15) {
            Header(tool: .tasks)
            HStack {
                TextField("Add a task", text: $draft).textFieldStyle(.plain).focused($focusing).onSubmit {
                    insert()
                }
                Glyph("plus", "Add task", color: .sea, size: 24, bg: .tracery) { insert() }
            }.padding(11).plate(13)
            if s.data.tasks.isEmpty {
                Blank(
                    icon: "checkmark.circle", title: "No tasks yet",
                    subtitle: "Type a task above and press Return.", tint: .sea)
            } else {
                ScrollView {
                    VStack(spacing: 7) {
                        ForEach(s.data.tasks.sorted { !$0.completed && $1.completed }) { item in
                            HStack(alignment: .top) {
                                Button {
                                    if let i = s.data.tasks.firstIndex(where: { $0.id == item.id }) {
                                        s.data.tasks[i].completed.toggle()
                                    }
                                } label: {
                                    HStack(alignment: .top, spacing: 10) {
                                        Image(systemName: item.completed ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(item.completed ? Color.sea : Color.subtle)
                                        Text(item.text).strikethrough(item.completed).foregroundStyle(
                                            item.completed ? Color.subtle : .white
                                        ).multilineTextAlignment(.leading)
                                        Spacer()
                                    }.padding(.top, 3)
                                }
                                Glyph("xmark", "Remove task", color: .subtle, size: 21) {
                                    s.data.tasks.removeAll { $0.id == item.id }
                                }
                            }.padding(10).plate(12)
                        }
                    }.animation(s.quick, value: s.data.tasks)
                }
            }
            HStack {
                Text("\(s.data.tasks.filter{!$0.completed}.count) remaining").foregroundStyle(.secondary)
                Spacer()
                Button("Clear completed") { s.data.tasks.removeAll { $0.completed } }.foregroundStyle(
                    Color.sea)
            }
        }.padding(20).onAppear { focusing = true }
    }
}
struct Desk: View {
    @EnvironmentObject var s: Store
    @ObservedObject var player: Player
    @ObservedObject var timer: FocusTimer
    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                Color.black
                if let cover = player.cover {
                    Image(nsImage: cover).resizable().scaledToFill().frame(
                        width: geo.size.width, height: geo.size.height
                    ).clipped().blur(radius: 75).opacity(0.42)
                } else {
                    RadialGradient(
                        colors: [Color.white.opacity(0.12), Color.white.opacity(0.045), .black],
                        center: .init(x: 0.5, y: 0.26), startRadius: 0, endRadius: side * 0.97)
                }
                VStack(spacing: side * 0.025) {
                    Spacer()
                    TimelineView(.periodic(from: .now, by: 1)) { c in
                        VStack(spacing: 1) {
                            Text(c.date.formatted(date: .complete, time: .omitted)).font(
                                .system(size: side * 0.032, weight: .semibold, design: .rounded))
                            Text(c.date.formatted(date: .omitted, time: .shortened)).font(
                                .system(size: side * 0.165, weight: .bold, design: .rounded)
                            ).monospacedDigit().tracking(-4)
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [.white, Color.iris.opacity(0.7)], startPoint: .top,
                                        endPoint: .bottom))
                        }
                    }
                    if timer.running {
                        Label(stamp(Double(timer.left)), systemImage: "timer").font(.title2.monospacedDigit())
                            .foregroundStyle(Color.apricot)
                    }
                    Spacer()
                    if !player.currentLine.isEmpty {
                        Text(player.currentLine).font(.system(size: side * 0.036, weight: .semibold))
                            .lineLimit(2).multilineTextAlignment(.center)
                            .contentTransition(.opacity).animation(s.quick, value: player.currentLine).frame(
                                maxWidth: geo.size.width * 0.8)
                    }
                    HStack(spacing: 16) {
                        Album(player: player, size: 78)
                        VStack(alignment: .leading, spacing: 7) {
                            Text(player.title).font(.title3.bold()).lineLimit(1)
                            Text(player.artist).foregroundStyle(.secondary).lineLimit(1)
                            ProgressReader(clock: player.clock) { seconds in
                                Meter(value: seconds / max(1, player.duration), tint: .iris)
                            }
                        }
                        Transport(p: player, size: 34)
                    }.padding(18).frame(width: min(geo.size.width - 60, 565)).plate(27)
                    Spacer()
                }
                .frame(width: geo.size.width, height: geo.size.height)
                VStack {
                    HStack {
                        Spacer()
                        Glyph("xmark", "Exit desk clock", size: 36, bg: .tracery) { s.closePanel(.desk) }
                    }
                    Spacer()
                }.padding(40)
            }.frame(width: geo.size.width, height: geo.size.height)
        }.knotchStyle()
    }
}

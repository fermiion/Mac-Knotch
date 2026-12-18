import AppKit
import SwiftUI

struct Calculate {
    let chars: [Character]
    var i = 0
    var token: Character? { i < chars.count ? chars[i] : nil }
    mutating func eat(_ c: Character) -> Bool {
        if token == c {
            i += 1
            return true
        }
        return false
    }
    mutating func expression(_ level: Int = 0) -> Double? {
        guard level < 64 else { return nil }
        var x: Double
        if eat("(") {
            guard let v = expression(), eat(")") else { return nil }
            x = v
        } else if eat("-") {
            guard let v = expression(3) else { return nil }
            x = -v
        } else if eat("+") {
            guard let v = expression(3) else { return nil }
            x = v
        } else {
            let start = i
            while let t = token, t.isNumber || t == "." { i += 1 }
            guard i > start, let v = Double(String(chars[start..<i])) else { return nil }
            x = v
        }
        while let op = token {
            if op == "%" {
                x /= 100
                i += 1
                continue
            }
            guard let power = ["+": 1, "-": 1, "*": 2, "/": 2, "^": 3][String(op)], power >= level else {
                break
            }
            i += 1
            guard let y = expression(power + (op == "^" ? 0 : 1)) else { return nil }
            switch op {
            case "+": x += y
            case "-": x -= y
            case "*": x *= y
            case "/": x /= y
            default: x = pow(x, y)
            }
        }
        return x.isFinite ? x : nil
    }
    static func result(_ text: String) -> String? {
        guard !text.isEmpty, text.utf8.count < 220 else { return nil }
        let parts = text.split(whereSeparator: { $0.isWhitespace })
        guard !parts.isEmpty else { return nil }
        func numeric(_ c: Character) -> Bool { c.isNumber || c == "." }
        for (a, b) in zip(parts, parts.dropFirst()) {
            if let left = a.last, let right = b.first, numeric(left) && numeric(right) { return nil }
        }
        var parser = Calculate(
            chars: Array(
                parts.joined().replacingOccurrences(of: "×", with: "*")
                    .replacingOccurrences(of: "÷", with: "/").replacingOccurrences(of: "−", with: "-")))
        guard let v = parser.expression(), parser.token == nil else { return nil }
        return String(format: "%.12g", v)
    }
}
struct Match: Identifiable {
    var id: String
    var label: String
    var icon: String
    var tint: Color
    var group: String
    var file: URL? = nil
    var action: () -> Void
}
struct SearchView: View {
    @EnvironmentObject var s: Store
    let tool: Tool
    @LocalState var query = ""
    @LocalState var cursor = 0
    @LocalState var apps: [URL] = []
    @FocusState var focus: Bool
    var results: [Match] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var rows: [Match] = []
        if let number = Calculate.result(q) {
            rows.append(
                Match(id: "result", label: number, icon: "equal", tint: .sea, group: "Copy result") {
                    s.copyText(number)
                })
        }
        if tool == .calc { return rows }
        if q.hasSuffix("m"), let minutes = Int(q.dropLast()), (1...1440).contains(minutes) {
            rows.append(
                Match(
                    id: "time", label: "Start \(minutes) minute timer", icon: "timer", tint: .apricot,
                    group: "Focus"
                ) {
                    s.timer.reset(minutes)
                    s.timer.toggle()
                    s.route(.focus)
                })
        }
        if Entry.text(q).kind == .link, let url = URL(string: q) {
            rows.append(
                Match(id: "link", label: q, icon: "link", tint: .sky, group: "Open URL") {
                    NSWorkspace.shared.open(url)
                })
        }
        let choices =
            q.isEmpty
            ? [.files, .clipboard, .notes, .capture, .music, .focus, .settings]
            : Tool.allCases.filter { $0 != .launcher && $0.rawValue.localizedCaseInsensitiveContains(q) }
        for t in choices {
            rows.append(
                Match(id: t.rawValue, label: t.rawValue, icon: t.icon, tint: t.tint, group: "Mac Knotch") {
                    s.route(t)
                })
        }
        if !q.isEmpty {
            for url in apps.filter({
                $0.deletingPathExtension().lastPathComponent.localizedCaseInsensitiveContains(q)
            }).prefix(12) {
                rows.append(
                    Match(
                        id: url.path, label: url.deletingPathExtension().lastPathComponent, icon: "app",
                        tint: .sky, group: "Application", file: url
                    ) { NSWorkspace.shared.open(url) })
            }
            for n in s.data.notes.filter({ $0.text.localizedCaseInsensitiveContains(q) }).prefix(5) {
                rows.append(
                    Match(id: n.id.uuidString, label: n.title, icon: "note.text", tint: .lemon, group: "Note")
                    {
                        s.currentNote = n.id
                        s.route(.notes)
                    })
            }
            for t in s.data.trays {
                for f in t.items.filter({ $0.matches(q) }).prefix(5) {
                    rows.append(
                        Match(
                            id: t.id.uuidString + f.id.uuidString, label: f.title, icon: f.symbol, tint: .sky,
                            group: t.name, file: f.file
                        ) {
                            if let u = f.file ?? f.link { NSWorkspace.shared.open(u) } else { s.copy([f]) }
                        })
                }
            }
            for c in s.clips.filter({ $0.matches(q) }).prefix(6) {
                rows.append(
                    Match(
                        id: "clip" + c.id.uuidString, label: c.title, icon: c.symbol, tint: .sea,
                        group: "Copy"
                    ) { s.copy([c]) })
            }
            rows.append(
                Match(id: "new", label: "New note · " + q, icon: "plus", tint: .lemon, group: "Notes") {
                    s.newNote(q)
                })
        }
        return rows
    }
    func run(_ row: Match) {
        s.closePanel(tool)
        row.action()
    }
    var body: some View {
        let rows = results
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Art(tool: tool, size: 28)
                TextField(
                    tool == .calc ? "Enter a calculation" : "Search apps, files, notes and actions",
                    text: $query
                )
                .font(.system(size: 21, weight: .medium)).textFieldStyle(.plain).focused($focus)
                .onSubmit { if rows.indices.contains(cursor) { run(rows[cursor]) } }
                .onKeyPress(.downArrow) {
                    cursor = min(cursor + 1, max(0, rows.count - 1))
                    return .handled
                }
                .onKeyPress(.upArrow) {
                    cursor = max(cursor - 1, 0)
                    return .handled
                }
                .onChange(of: query) { _, _ in cursor = 0 }
                Glyph("xmark", "Close", size: 24, bg: .tracery) { s.closePanel(tool) }
            }.padding(.horizontal, 8).frame(height: 40)
            Divider()
            if tool == .calc && rows.isEmpty {
                Text("Try (120 + 45) × 1.18").foregroundStyle(.secondary).frame(maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 3) {
                            ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                                Button {
                                    run(row)
                                } label: {
                                    HStack(spacing: 13) {
                                        if let u = row.file {
                                            Image(nsImage: NSWorkspace.shared.icon(forFile: u.path))
                                                .resizable().frame(width: 25, height: 25)
                                        } else if row.group == "Mac Knotch",
                                            let match = Tool(rawValue: row.id)
                                        {
                                            Art(tool: match, size: 26)
                                        } else {
                                            Image(systemName: row.icon).foregroundStyle(row.tint).frame(
                                                width: 25, height: 25)
                                        }
                                        Text(row.label).font(.system(size: 14, weight: .medium)).lineLimit(1)
                                        Spacer()
                                        Text(row.group).font(.caption).foregroundStyle(.secondary)
                                        if i == cursor {
                                            Image(systemName: "return").foregroundStyle(Color.iris)
                                        }
                                    }.padding(.horizontal, 12).frame(height: 42).background(
                                        i == cursor ? Color.white.opacity(0.13) : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 12))
                                }.id(i)
                            }
                        }
                    }.onChange(of: cursor) { _, v in proxy.scrollTo(v) }
                }
            }
            HStack {
                HStack(spacing: 6) {
                    Emblem(side: 16)
                    Text("Mac Knotch").font(.caption.bold()).foregroundStyle(.secondary)
                }
                Spacer()
                Text(tool == .calc ? "↵  Copy result" : "↑ ↓  Select      ↵  Open      Esc  Close").font(
                    .caption
                ).foregroundStyle(.secondary)
            }
        }.padding(18).onAppear {
            focus = true
            guard tool == .launcher else { return }
            let dirs = [
                "/Applications", "/System/Applications", "/System/Applications/Utilities",
                NSHomeDirectory() + "/Applications",
            ]
            apps = dirs.flatMap {
                (try? FileManager.default.contentsOfDirectory(
                    at: URL(fileURLWithPath: $0), includingPropertiesForKeys: nil, options: .skipsHiddenFiles))
                    ?? []
            }
            .filter { $0.pathExtension == "app" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        }
    }
}
struct HistoryView: View {
    @EnvironmentObject var s: Store
    @LocalState var query = ""
    @LocalState var filter = "All"
    @LocalState var confirm = false
    @FocusState var focus: Bool
    var items: [Entry] {
        s.clips.filter {
            (filter == "All" || filter == $0.kind.rawValue || (filter == "Pinned" && $0.pinned))
                && $0.matches(query)
        }
    }
    func edit(_ e: Entry, _ block: (inout Entry) -> Void) {
        guard let index = s.clips.firstIndex(where: { $0.id == e.id }) else { return }
        block(&s.clips[index])
        s.clips = s.clips.filter(\.pinned) + s.clips.filter { !$0.pinned }
        s.clipboard.save()
    }
    func copy(_ e: Entry) {
        s.copy([e])
        s.closePanel(.clipboard)
    }
    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Glyph("rectangle.stack.fill", "Clipboard Ribbon", color: .sea, size: 26, bg: .tracery) {
                    s.closePanel(.clipboard)
                    s.route(.ribbon)
                }
                Header(tool: .clipboard)
            }
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search content, source or tag", text: $query).textFieldStyle(.plain).focused(
                    $focus
                ).onSubmit { if let e = items.first { copy(e) } }
                Picker("", selection: $filter) {
                    ForEach(["All", "Pinned", "Text", "Link", "Color", "Code", "File", "Image"], id: \.self) {
                        Text($0)
                    }
                }.frame(width: 110).labelsHidden()
            }.padding(.horizontal, 12).frame(height: 40).plate(13)
            if items.isEmpty {
                Blank(
                    icon: "clipboard",
                    title: s.prefs.clipboard ? "No matching clips" : "Clipboard history is off",
                    subtitle: s.prefs.clipboard
                        ? "New copies appear here."
                        : "Enable history to keep new copies in memory on this Mac.", tint: .sea)
            } else {
                ScrollView {
                    LazyVStack(spacing: 7) {
                        ForEach(items) { e in
                            HStack(spacing: 12) {
                                Button {
                                    copy(e)
                                } label: {
                                    HStack(spacing: 12) {
                                        Thumbnail(entry: e, side: 35)
                                        VStack(alignment: .leading, spacing: 5) {
                                            Text(e.kind == .link ? e.value : e.title).font(
                                                .system(size: 14, weight: .medium)
                                            ).lineLimit(2).multilineTextAlignment(.leading)
                                            Text(
                                                [
                                                    e.source, e.kind.rawValue, e.tag,
                                                    e.date.formatted(date: .abbreviated, time: .shortened),
                                                ].filter { !$0.isEmpty }.joined(separator: "  ·  ")
                                            ).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                        }
                                        Spacer()
                                    }
                                }
                                Glyph(
                                    e.pinned ? "pin.fill" : "pin", "Pin", color: e.pinned ? .lemon : .subtle,
                                    size: 24
                                ) { edit(e) { $0.pinned.toggle() } }
                                Glyph("tray.and.arrow.down", "Add to tray", color: .sky, size: 24) {
                                    s.add([e], to: s.main, reveal: true)
                                }
                                Glyph("xmark", "Remove", color: .subtle, size: 22) {
                                    s.clips.removeAll { $0.id == e.id }
                                    s.clipboard.save()
                                }
                            }.padding(12).plate(14)
                                .contextMenu {
                                    Button("Copy") { copy(e) }
                                    Button("Edit tag…") {
                                        if let tag = s.files.ask("Tag", e.tag) { edit(e) { $0.tag = tag } }
                                    }
                                    if e.image == nil { Button("Create Note") { s.newNote(e.value) } }
                                    Button("Save as File") { s.files.export(e, to: s.main) }
                                }
                        }
                    }
                }
            }
            HStack {
                Pill(
                    s.prefs.clipboard ? "Pause history" : "Enable history",
                    s.prefs.clipboard ? "pause.fill" : "play.fill", tint: .sea
                ) {
                    s.prefs.clipboard.toggle()
                    s.clipboard.monitor()
                }
                Text(
                    s.prefs.pendingClipDeletion == true
                        ? "Deletion pending" : s.prefs.savedClips ? "Encrypted" : "Memory only"
                ).font(.caption).foregroundStyle(
                    .secondary)
                Spacer()
                Glyph("trash", "Clear history", color: .subtle, size: 26) { confirm = true }
            }
        }.padding(20).onAppear { focus = true }
            .alert("Clear unpinned clips?", isPresented: $confirm) {
                Button("Cancel", role: .cancel) {}
                Button("Clear", role: .destructive) {
                    s.clips.removeAll { !$0.pinned }
                    s.clipboard.save()
                }
            }
    }
}
struct NotesView: View {
    @EnvironmentObject var s: Store
    @LocalState var search = ""
    @LocalState var confirm = false
    @FocusState var focus: Bool
    var body: some View {
        VStack(spacing: 15) {
            HStack {
                Glyph("checklist", "Tasks", color: .lemon, size: 26, bg: .tracery) { s.route(.tasks) }
                Header(tool: .notes)
            }
            HStack(spacing: 13) {
                VStack(spacing: 9) {
                    TextField("Find a note", text: $search).textFieldStyle(.roundedBorder)
                    ScrollView {
                        VStack(spacing: 5) {
                            ForEach(
                                s.data.notes.filter {
                                    search.isEmpty || $0.text.localizedCaseInsensitiveContains(search)
                                }.sorted { $0.pinned && !$1.pinned }
                            ) { note in
                                Button {
                                    s.currentNote = note.id
                                    focus = true
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text((note.pinned ? "★  " : "") + note.title).lineLimit(1)
                                        Text(note.edited.formatted(date: .abbreviated, time: .shortened))
                                            .foregroundStyle(.secondary).font(.caption2)
                                    }.padding(9).frame(maxWidth: .infinity, alignment: .leading)
                                        .background(
                                            s.currentNote == note.id ? Color.lemon.opacity(0.14) : .clear,
                                            in: RoundedRectangle(cornerRadius: 10))
                                }
                            }
                        }
                    }
                    Pill("New note", "plus", tint: .lemon) {
                        s.newNote()
                        focus = true
                    }
                }.frame(width: 175)
                VStack(spacing: 9) {
                    TextEditor(
                        text: Binding(
                            get: { s.note.text },
                            set: { v in
                                let index = s.noteIndex
                                s.data.notes[index].text = v
                                s.data.notes[index].edited = Date()
                            })
                    ).scrollContentBackground(.hidden).font(.system(size: 16)).lineSpacing(5).focused($focus)
                        .padding(13).plate(15)
                    HStack {
                        Glyph(s.note.pinned ? "pin.fill" : "pin", "Pin", color: .lemon) {
                            let i = s.noteIndex
                            s.data.notes[i].pinned.toggle()
                        }
                        Glyph("checklist", "Add task") {
                            let i = s.noteIndex
                            s.data.notes[i].text += "\n☐ "
                            focus = true
                        }
                        Glyph("doc.on.doc", "Copy") { s.copyText(s.note.text) }
                        Glyph("text.alignleft", "Teleprompter") { s.route(.prompt) }
                        Spacer()
                        Text("\(s.note.text.split(whereSeparator:\.isWhitespace).count) words").font(.caption)
                            .foregroundStyle(.secondary)
                        Glyph("trash", "Delete note", color: .subtle) { confirm = true }
                    }
                }
            }
        }.padding(20).onAppear { focus = true }
            .alert("Delete this note?", isPresented: $confirm) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    let index = s.noteIndex
                    if s.data.notes.count == 1 {
                        s.data.notes = [Note()]
                    } else {
                        s.data.notes.remove(at: index)
                    }
                    s.currentNote = s.data.notes[0].id
                }
            }
    }
}

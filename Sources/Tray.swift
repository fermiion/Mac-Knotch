import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct Thumbnail: View {
    let entry: Entry
    var side: CGFloat = 40
    var body: some View {
        Group {
            if let url = entry.file {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().interpolation(.high)
                    .scaledToFit()
            } else if let img = EntryPreview.get(entry)?.image {
                Image(nsImage: img).resizable().scaledToFill().frame(width: side, height: side).clipShape(
                    RoundedRectangle(cornerRadius: 8))
            } else if entry.kind == .color, let hex = Int(entry.value.dropFirst(), radix: 16) {
                RoundedRectangle(cornerRadius: 9).fill(
                    Color(
                        red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255,
                        blue: Double(hex & 255) / 255))
            } else {
                Image(systemName: entry.symbol).font(.system(size: side * 0.45, weight: .medium))
                    .foregroundStyle(entry.kind == .link ? Color.sky : .iris)
                    .frame(width: side, height: side).plate(10)
            }
        }.frame(width: side, height: side)
    }
}
private final class DragSource: NSView, NSDraggingSource {
    var down: NSEvent?
    var items: () -> [Entry] = { [] }
    var onClick: (NSEvent) -> Void = { _ in }
    var onExport: ([Entry]) -> Void = { _ in }
    var dragging: [Entry] = []
    override func mouseDown(with event: NSEvent) { down = event }
    override func mouseUp(with event: NSEvent) {
        if down != nil { onClick(event) }
        down = nil
    }
    override func mouseDragged(with event: NSEvent) {
        guard let down,
            hypot(
                down.locationInWindow.x - event.locationInWindow.x,
                down.locationInWindow.y - event.locationInWindow.y) > 3
        else { return }
        self.down = nil
        dragging = items()
        guard !dragging.isEmpty else { return }
        let point = convert(event.locationInWindow, from: nil)
        let data = dragging.map { entry in
            let item = NSDraggingItem(pasteboardWriter: entry.writer)
            let icon =
                entry.file.map { NSWorkspace.shared.icon(forFile: $0.path) } ?? EntryPreview.get(entry)?.image
                ?? NSImage(systemSymbolName: entry.symbol, accessibilityDescription: entry.title)
            item.setDraggingFrame(
                NSRect(x: point.x - 20, y: point.y - 20, width: 40, height: 40), contents: icon)
            return item
        }
        beginDraggingSession(with: data, event: event, source: self).draggingFormation = .stack
    }
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext)
        -> NSDragOperation
    { .copy }
    func draggingSession(
        _ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation
    ) {
        if !operation.isEmpty && !(window?.frame.contains(screenPoint) ?? true) { onExport(dragging) }
        dragging = []
    }
}
private struct DragTile: NSViewRepresentable {
    let items: () -> [Entry]
    let click: (NSEvent) -> Void
    let finish: ([Entry]) -> Void
    func makeNSView(context: Context) -> DragSource { DragSource() }
    func updateNSView(_ view: DragSource, context: Context) {
        view.items = items
        view.onClick = click
        view.onExport = finish
    }
}
enum TrayPages {
    static let columns = 5
    static let capacity = columns * 2
    static func count(_ total: Int) -> Int { (total + capacity - 1) / capacity }
    static func range(_ page: Int, total: Int) -> Range<Int> {
        let first = min(page * capacity, total)
        return first..<min(first + capacity, total)
    }
}

// Hover invalidates just this tile, even while the pointer crosses a scrolling page.
private struct TileChrome: ViewModifier {
    let selected: Bool
    let remove: () -> Void
    @LocalState private var hovered = false
    func body(content: Content) -> some View {
        content.background(
            selected ? Color(red: 0.32, green: 0.35, blue: 1) : hovered ? Color.tracery : .clear,
            in: RoundedRectangle(cornerRadius: 13)
        )
        .overlay(alignment: .topTrailing) {
            if hovered {
                Glyph("xmark", "Remove from tray", size: 19, bg: Color(white: 0.28), action: remove)
                    .padding(2)
            }
        }
        .onHover { hovered = $0 }
    }
}

struct TrayPanel: View {
    @EnvironmentObject var s: Store
    var id: UUID
    @LocalState private var selected = Set<UUID>()
    @LocalState private var confirm = false
    @LocalState private var page: Int? = 0
    var compact = false
    var tray: Tray { s.tray(id) }
    var entries: [Entry] { tray.items }
    var tint: Color { Color.accents[tray.color % Color.accents.count] }
    var chosen: [Entry] { entries.filter { selected.contains($0.id) } }
    func selection(_ entry: Entry) -> [Entry] { selected.contains(entry.id) ? chosen : [entry] }
    func forget(_ list: [Entry]) {
        let ids = Set(list.map(\.id))
        s.change(id) { $0.items.removeAll { ids.contains($0.id) } }
        selected.subtract(ids)
    }
    func open(_ e: Entry) {
        if let url = e.file ?? e.link { NSWorkspace.shared.open(url) } else { s.copy([e]) }
    }
    @ViewBuilder func menu(_ e: Entry) -> some View {
        let list = selection(e)
        let urls = list.compactMap(\.file)
        if let url = e.file {
            Button("Open") { open(e) }
            Button("Quick Look") { s.files.quickLook(urls) }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting(urls) }
            Button("Rename Original…") { s.files.rename(url) }
            Button("Copy Path") { s.copyText(url.path) }
            Menu("Transform") {
                Button("Create ZIP") { s.files.zip(urls, id: id) }
                if UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true {
                    Divider()
                    ForEach(Conversion.allCases, id: \.self) { format in
                        Button(format.rawValue) { s.files.convert(url, format, id: id) }
                    }
                    Divider()
                    Button("Copy Text from Image") { s.files.recognize(url) }
                    Button("Read Barcode") { s.files.recognize(url, qr: true) }
                }
                if url.pathExtension.lowercased() == "zip" {
                    Button("Open in Archive Utility") { NSWorkspace.shared.open(url) }
                }
            }
            if UTType(filenameExtension: url.pathExtension)?.conforms(to: .audio) == true {
                Button("Add to Queue") {
                    s.player.enqueue(urls)
                    s.route(.music)
                }
            }
            ShareLink(items: urls) { Text("Share…") }
            Button("AirDrop…") { NSSharingService(named: .sendViaAirDrop)?.perform(withItems: urls) }
        } else {
            if e.link != nil { Button("Open Link") { open(e) } }
            Button("Save as File") { s.files.export(e, to: id) }
            if e.kind != .image { Button("Create Note") { s.newNote(e.value) } }
        }
        Divider()
        Button(e.pinned ? "Unpin" : "Pin") {
            var updated = e
            updated.pinned.toggle()
            s.change(id) { t in
                t.items.removeAll { $0.id == e.id }
                t.insert([updated])
            }
        }
        Button("Copy \(list.count > 1 ? "\(list.count) Items":"")") { s.copy(list) }
        Menu("Send to Tray") {
            ForEach(s.data.trays.filter { $0.id != id }) { tray in
                Button(tray.name) { s.add(list, to: tray.id, reveal: true) }
            }
        }
        Button("Remove from Tray", role: .destructive) { forget(list) }
    }
    func tile(_ item: Entry, grid: Bool) -> some View {
        let isSelected = selected.contains(item.id)
        return Group {
            if grid {
                PreviewTile(entry: item, compact: compact)
            } else {
                HStack(spacing: 10) {
                    Thumbnail(entry: item, side: 30)
                    Text(item.title).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Text(item.kind.rawValue).font(.caption).foregroundStyle(.secondary)
                }.padding(.horizontal, 12).frame(height: 42)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 13).strokeBorder(isSelected ? Color.white.opacity(0.19) : .clear)
        )
        .overlay(alignment: .topLeading) {
            if item.pinned { Image(systemName: "pin.fill").font(.caption2).foregroundStyle(tint).padding(5) }
        }
        .overlay(
            DragTile(
                items: { selection(item) },
                click: { event in
                    if event.clickCount == 2 {
                        open(item)
                    } else if !event.modifierFlags.intersection([.command, .shift]).isEmpty {
                        if isSelected { selected.remove(item.id) } else { selected.insert(item.id) }
                    } else {
                        selected = isSelected ? [] : [item.id]
                    }
                }, finish: { list in if s.prefs.hideAfterDrag { forget(list.filter { !$0.pinned }) } })
        )
        .modifier(TileChrome(selected: isSelected, remove: { forget([item]) }))
        .contextMenu { menu(item) }.help(item.value)
    }
    private var pagedGrid: some View {
        let items = entries
        let count = TrayPages.count(items.count)
        let current = min(page ?? 0, max(0, count - 1))
        return VStack(spacing: 2) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(0..<count, id: \.self) { n in
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4),
                                                  count: TrayPages.columns), spacing: 4) {
                            ForEach(items[TrayPages.range(n, total: items.count)]) { item in
                                tile(item, grid: true)
                            }
                        }
                        .frame(maxHeight: .infinity, alignment: .top)
                        .containerRelativeFrame(.horizontal).id(n)
                    }
                }.scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $page)
            .scrollDisabled(count < 2)
            .onChange(of: count) { _, total in
                if (page ?? 0) >= total { page = max(0, total - 1) }
            }
            if count > 1 {
                HStack(spacing: 8) {
                    Glyph("chevron.left", "Previous files", size: 20) {
                        withAnimation(s.quick) { page = current - 1 }
                    }.disabled(current == 0)
                    Text("\(current + 1) / \(count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    Glyph("chevron.right", "Next files", size: 20) {
                        withAnimation(s.quick) { page = current + 1 }
                    }.disabled(current + 1 >= count)
                }
            }
        }
    }
    @ViewBuilder var tools: some View {
        HStack(spacing: 6) {
            if compact {
                Glyph(
                    chosen.count == entries.count && !entries.isEmpty
                        ? "checkmark.circle" : "checkmark.circle.fill", "Select all", size: 27,
                    bg: .white.opacity(0.14)
                ) {
                    if chosen.count == entries.count {
                        selected.removeAll()
                    } else {
                        selected = Set(entries.map(\.id))
                    }
                }
            } else {
                Glyph("chevron.left", "Close tray", size: 29, bg: .white.opacity(0.14)) { s.closeTray(id) }
                Menu {
                    ForEach(s.data.trays) { t in Button(t.name) { s.openTray(t.id) } }
                    Divider()
                    Button("New Tray") { s.newTray() }
                    Button("Rename…") {
                        if let v = s.files.ask("Tray name", tray.name), !v.isEmpty {
                            s.change(id) { $0.name = v }
                        }
                    }
                    Button("Change Color") { s.change(id) { $0.color = ($0.color + 1) % 5 } }
                    if id != s.floating && entries.isEmpty {
                        Button("Delete Empty Tray") {
                            s.closeTray(id)
                            s.data.trays.removeAll { $0.id == id }
                        }
                    }
                } label: {
                    Text(tray.name).font(.system(size: 14, weight: .bold)).lineLimit(1).truncationMode(.tail)
                }.menuStyle(.borderlessButton).tint(.white).frame(
                    maxWidth: chosen.isEmpty ? 168 : 95, alignment: .leading)
            }
            if !chosen.isEmpty {
                Glyph("doc.on.doc.fill", "Copy selection", size: 26, bg: .tracery) { s.copy(chosen) }
                Glyph("minus.circle", "Remove selection", size: 26, bg: .tracery) { forget(chosen) }
            }
            Spacer(minLength: 0)
            if !chosen.compactMap(\.file).isEmpty {
                Glyph("eye", "Quick Look", size: 26, bg: .tracery) {
                    s.files.quickLook(chosen.compactMap(\.file))
                }
                Glyph("archivebox.fill", "Create ZIP", size: 26, bg: .tracery) {
                    s.files.zip(chosen.compactMap(\.file), id: id)
                }
            }
            if s.busy > 0 { ProgressView().controlSize(.small) }
            if compact {
                Glyph("basket.fill", "Floating tray", size: 27, bg: .white.opacity(0.14)) {
                    s.route(.floating)
                }
            } else {
                HStack(spacing: 0) {
                    Glyph(
                        "square.grid.2x2.fill", "Grid", size: 28,
                        bg: tray.grid ? .white.opacity(0.18) : .clear
                    ) { s.change(id) { $0.grid = true } }
                    Glyph("list.bullet", "List", size: 28, bg: tray.grid ? .clear : .white.opacity(0.18)) {
                        s.change(id) { $0.grid = false }
                    }
                }.padding(2).background(.white.opacity(0.12), in: Capsule())
            }
            Glyph("trash.fill", "Clear unpinned items", size: 27, bg: .white.opacity(0.14)) { confirm = true }
                .disabled(entries.isEmpty)
        }
    }
    var body: some View {
        VStack(spacing: compact ? 9 : 13) {
            tools
            if entries.isEmpty {
                VStack(spacing: 9) {
                    Image(systemName: "tray.and.arrow.down").font(.system(size: 29, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                    Text("Drop files here").font(.system(size: 14, weight: .semibold))
                    HStack(spacing: 9) {
                        Pill("Add files", "plus", tint: .white) { s.files.choose(id) }
                        Pill("Paste", "doc.on.clipboard", tint: .white) {
                            s.add(Paste.read(.general), to: id)
                        }
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if compact {
                pagedGrid
            } else {
                ScrollView {
                    if tray.grid {
                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 5
                        ) { ForEach(entries) { tile($0, grid: true) } }
                    } else {
                        LazyVStack(spacing: 5) { ForEach(entries) { tile($0, grid: false) } }
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }.padding(compact ? 0 : 16)
            .contextMenu {
                Button("Add Files…") { s.files.choose(id) }
                Button("Paste") { s.add(Paste.read(.general), to: id) }
                Button("Select All") { selected = Set(entries.map(\.id)) }
                Button("Show Floating Tray") { s.route(.floating) }
            }
            .animation(compact ? nil : s.quick, value: compact ? [] : entries.map(\.id))
            .alert("Remove unpinned items?", isPresented: $confirm) {
                Button("Cancel", role: .cancel) {}
                Button("Clear Tray", role: .destructive) { forget(entries.filter { !$0.pinned }) }
            } message: {
                Text("Original files stay in Finder.")
            }
    }
}

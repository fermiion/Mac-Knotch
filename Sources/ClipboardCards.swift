import AppKit
import SwiftUI

enum ClipGroup: String, CaseIterable, Identifiable {
    case all = "All"
    case pinned = "Pinned"
    case color = "Colors"
    case link = "Links"
    case image = "Images"
    case code = "Code"
    case text = "Text"
    case file = "Files"
    var id: Self { self }
    var icon: String {
        switch self {
        case .all: "clock.arrow.circlepath"
        case .pinned: "pin.fill"
        case .color: "paintpalette.fill"
        case .link: "link"
        case .image: "photo.fill"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .text: "text.alignleft"
        case .file: "doc.fill"
        }
    }
    func includes(_ e: Entry) -> Bool {
        switch self {
        case .all: true
        case .pinned: e.pinned
        case .color: e.kind == .color
        case .link: e.kind == .link
        case .image: e.kind == .image
        case .code: e.kind == .code
        case .text: e.kind == .text
        case .file: e.kind == .file
        }
    }
}

struct ClipRibbon: View {
    @EnvironmentObject var s: Store
    var compact = false
    @LocalState var group = ClipGroup.all
    @LocalState var query = ""
    @LocalState var searching = false
    @LocalState var grid = false
    @FocusState var focused: Bool
    @Namespace var highlight
    var visible: [Entry] { s.clips.filter { group.includes($0) && $0.matches(query) } }
    func use(_ e: Entry) {
        s.copy([e])
        if !compact { s.closePanel(.ribbon) }
    }
    func history() {
        if !compact { s.closePanel(.ribbon) }
        s.route(.clipboard)
    }
    var body: some View {
        VStack(spacing: compact ? 8 : 6) {
            if compact { smallBar } else { bar }
            if visible.isEmpty {
                if s.prefs.clipboard || !s.clips.isEmpty {
                    Blank(
                        icon: "rectangle.stack", title: "No clips found",
                        subtitle: group == .all ? "Copy something to add it here." : "Try another filter.")
                } else {
                    Pill("Enable clipboard history", "play.fill", tint: .sky) {
                        s.prefs.clipboard = true
                        s.clipboard.monitor()
                    }.frame(maxHeight: .infinity)
                }
            } else {
                GeometryReader { geo in
                    let spacing: CGFloat = compact ? 9 : 7
                    let cols: CGFloat =
                        compact ? 3 : max(3, ceil((geo.size.width + spacing) / (geo.size.height + spacing)))
                    let side = min(geo.size.height, floor((geo.size.width + spacing) / cols - spacing))
                    let rows = grid ? 2 : 1
                    let cardSize = grid ? floor((side - spacing) / 2) : side
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHGrid(
                            rows: Array(repeating: GridItem(.fixed(cardSize), spacing: spacing), count: rows),
                            spacing: spacing
                        ) {
                            ForEach(visible) { entry in
                                ClipCard(
                                    entry: entry, side: cardSize, compact: compact || grid,
                                    copy: { use(entry) })
                            }
                        }
                    }.id(group).frame(
                        width: compact ? side * 3 + spacing * 2 : geo.size.width, height: geo.size.height,
                        alignment: .center
                    ).frame(maxWidth: .infinity)
                }
            }
        }.padding(compact ? 0 : 8)
            .animation(s.quick, value: group)
            .animation(s.quick, value: grid)
    }
    var smallBar: some View {
        HStack(spacing: 5) {
            Button {
                group = .all
            } label: {
                Label("Clipboard", systemImage: "clock.arrow.circlepath").padding(.horizontal, 8).frame(
                    height: 23
                ).background(.white.opacity(group == .all ? 0.17 : 0.09), in: Capsule())
            }
            Menu {
                ForEach(ClipGroup.allCases) { item in
                    Button {
                        group = item
                    } label: {
                        Label(item.rawValue, systemImage: item.icon)
                    }
                }
            } label: {
                Label(
                    group == .all ? "Filter" : group.rawValue,
                    systemImage: group == .all ? "line.3.horizontal.decrease" : group.icon
                )
                .padding(.horizontal, 7).frame(height: 23).background(.white.opacity(0.13), in: Capsule())
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().tint(.white)
            Spacer(minLength: 0)
            Glyph("arrow.up.left.and.arrow.down.right", "Open history", size: 24, bg: .tracery) { history() }
        }.font(.system(size: 10.5, weight: .semibold)).lineLimit(1)
    }
    var bar: some View {
        HStack(spacing: 7) {
            HStack(spacing: 2) {
                Glyph("magnifyingglass", "Search copies", size: 25) {
                    searching.toggle()
                    if searching { DispatchQueue.main.async { focused = true } } else { query = "" }
                }
                if searching {
                    TextField("Search", text: $query).textFieldStyle(.plain).focused($focused)
                        .onSubmit { if let e = visible.first { use(e) } }.frame(maxWidth: 138)
                    Glyph("xmark", "Cancel search", size: 22) {
                        searching = false
                        query = ""
                    }
                } else {
                    Glyph("pin", "Pinned", color: group == .pinned ? .white : .subtle, size: 25) {
                        group = group == .pinned ? .all : .pinned
                    }
                }
            }.padding(3).background(.white.opacity(0.12), in: Capsule())
            Spacer(minLength: 0)
            HStack(spacing: 3) {
                ForEach([ClipGroup.all, .color, .link, .image, .code, .text, .file]) { item in
                    Button {
                        group = item
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: item.icon)
                            if group == item { Text(item.rawValue) }
                        }.foregroundStyle(.white.opacity(group == item ? 1 : 0.64)).font(
                            .system(size: 12, weight: .semibold)
                        )
                        .padding(.horizontal, 11).frame(height: 26)
                        .background {
                            if group == item {
                                Capsule().fill(.white.opacity(0.14)).matchedGeometryEffect(
                                    id: "filter", in: highlight)
                            }
                        }
                    }.help(item.rawValue)
                }
            }.padding(3).background(.white.opacity(0.08), in: Capsule()).layoutPriority(1)
            Spacer(minLength: 0)
            HStack(spacing: 2) {
                Glyph("list.bullet", "Open clipboard history", size: 25) { history() }
                Glyph("xmark", "Close", size: 25) { s.closePanel(.ribbon) }
            }.padding(3).background(.white.opacity(0.12), in: Capsule())
            HStack(spacing: 2) {
                Glyph("rectangle.split.3x1.fill", "Cards", size: 25, bg: !grid ? .tracery : .clear) {
                    grid = false
                }
                Glyph("square.grid.2x2.fill", "Grid", size: 25, bg: grid ? .tracery : .clear) { grid = true }
            }.padding(3).background(.white.opacity(0.12), in: Capsule())
        }.frame(height: 32)
    }
}

struct ClipCard: View {
    @EnvironmentObject var s: Store
    let entry: Entry
    let side: CGFloat
    let compact: Bool
    let copy: () -> Void
    @LocalState var hover = false
    var hex: Int { Int(entry.value.prefix(7).dropFirst(), radix: 16) ?? 0 }
    var rgb: [Int] { [hex >> 16, (hex >> 8) & 255, hex & 255] }
    var bg: Color {
        entry.kind == .color
            ? Color(red: Double(rgb[0]) / 255, green: Double(rgb[1]) / 255, blue: Double(rgb[2]) / 255)
            : Color(white: 0.16)
    }
    var ink: Color {
        entry.kind == .color && rgb[0] * 3 + rgb[1] * 6 + rgb[2] > 1400 ? .black : .white
    }
    var shape: RoundedRectangle { RoundedRectangle(cornerRadius: compact ? 10 : 12, style: .continuous) }
    var footerHeight: CGFloat { compact ? 24 : 33 }
    var body: some View {
        Button {
            copy()
        } label: {
            VStack(spacing: 0) {
                preview.frame(width: side, height: side - footerHeight).clipped()
                footer
            }.frame(width: side, height: side).foregroundStyle(ink).background(bg).clipShape(shape)
        }.overlay(shape.strokeBorder(.white.opacity(hover ? 0.70 : 0.08), lineWidth: hover ? 2 : 1))
            .overlay(alignment: .topTrailing) {
                HStack(spacing: 4) {
                    if entry.pinned { Image(systemName: "pin.fill").font(.caption) }
                    Menu {
                        actions
                    } label: {
                        Image(systemName: "ellipsis").font(.system(size: 11, weight: .bold)).frame(
                            width: 21, height: 21
                        ).background(.white.opacity(0.14), in: Circle())
                    }
                    .menuStyle(.borderlessButton).fixedSize().menuIndicator(.hidden)
                }.foregroundStyle(ink).tint(ink.opacity(0.72)).padding(7)
            }.contextMenu { actions }
            .onHover { hover = $0 }
    }
    @ViewBuilder var actions: some View {
        Button("Copy") { copy() }
        Button(entry.pinned ? "Unpin" : "Pin") {
            guard let i = s.clips.firstIndex(where: { $0.id == entry.id }) else { return }
            s.clips[i].pinned.toggle()
            s.clips = s.clips.filter(\.pinned) + s.clips.filter { !$0.pinned }
            s.clipboard.save()
        }
        Button("Add to tray") { s.add([entry], to: s.main, reveal: true) }
        if entry.image == nil { Button("Create note") { s.newNote(entry.value) } }
        Button("Save as file") { s.files.export(entry, to: s.main) }
        Divider()
        Button("Remove") {
            s.clips.removeAll { $0.id == entry.id }
            s.clipboard.save()
        }
    }
    var elapsed: String {
        let minutes = max(0, Int(-entry.date.timeIntervalSinceNow / 60))
        if minutes == 0 { return "Now" }
        if minutes < 60 { return String(minutes) + "m" }
        if minutes < 1440 { return String(minutes / 60) + "h" }
        return String(minutes / 1440) + "d"
    }
    var footer: some View {
        HStack(spacing: 4) {
            if let image = NSWorkspace.shared.runningApplications.first(where: {
                $0.localizedName == entry.source
            })?.icon {
                Image(nsImage: image).resizable().frame(width: 15, height: 15)
            } else {
                Image(systemName: entry.symbol).font(.system(size: 10, weight: .medium))
            }
            Text(compact || entry.source.isEmpty ? entry.kind.rawValue : entry.source).fontWeight(.semibold)
                .lineLimit(1)
            if compact { Text("·") } else { Spacer(minLength: 2) }
            Text(elapsed).opacity(0.72).lineLimit(1).minimumScaleFactor(0.72)
        }.font(.system(size: compact ? 9 : 10.5)).padding(.horizontal, compact ? 4 : 10).frame(
            width: side, height: footerHeight
        )
        .background(entry.kind == .image ? Color(white: 0.13) : .clear)
    }
    @ViewBuilder var preview: some View {
        switch entry.kind {
        case .image:
            if let image = EntryPreview.get(entry)?.image {
                Image(nsImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "photo")
            }
        case .color:
            VStack(spacing: 5) {
                Text(entry.value.uppercased()).font(.system(size: side * 0.095, weight: .bold))
                if !compact {
                    Text("RGB \(rgb[0]), \(rgb[1]), \(rgb[2])").font(.system(size: 12, weight: .medium))
                }
            }.offset(y: footerHeight / 2)
        case .link, .file:
            VStack(spacing: 4) {
                if entry.kind == .file {
                    Thumbnail(entry: entry, side: side * 0.34)
                } else {
                    Emblem(side: side * 0.30)
                }
                Text(entry.title).fontWeight(.semibold).lineLimit(1)
                if entry.kind == .link && !compact {
                    Text(entry.value).lineLimit(1).font(.caption).opacity(0.7)
                }
            }.padding(.horizontal, 8)
        case .text, .code:
            VStack(alignment: .leading, spacing: 9) {
                Text(entry.kind.rawValue).fontWeight(.bold).opacity(0.85)
                Text(entry.value).font(
                    .system(size: compact ? 11 : 13, design: entry.kind == .code ? .monospaced : .default)
                )
                .foregroundStyle(entry.kind == .code ? Color.iris : .white.opacity(0.88)).lineSpacing(3)
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }.padding(11).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

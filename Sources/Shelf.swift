import AppKit
import SwiftUI

struct QuickGroup: View {
    @EnvironmentObject var s: Store
    var size: CGFloat
    let tools: [Tool]
    var label: String
    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: size * 0.235, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [.white.opacity(0.085), .white.opacity(0.15)], startPoint: .top,
                        endPoint: .bottom)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.235, style: .continuous).strokeBorder(
                        .white.opacity(0.12)))
            VStack(alignment: .leading, spacing: size * 0.06) {
                ForEach(0..<min(3, (tools.count + 2) / 3), id: \.self) { row in
                    HStack(spacing: size * 0.05) {
                        ForEach(tools.dropFirst(row * 3).prefix(3)) { t in Art(tool: t, size: size * 0.225) }
                    }
                }
            }.padding(size * 0.11)
        }.frame(width: size, height: size)
    }
}
struct ShortcutsBlock: View {
    @EnvironmentObject var s: Store
    @LocalState var folder = false
    let tools: [Tool] = [.focus, .awake, .tasks]
    var body: some View {
        VStack(spacing: 9) {
            if folder {
                HStack(spacing: 24) {
                    icon(.focus)
                    icon(.awake)
                }
                HStack(spacing: 24) {
                    icon(.tasks)
                    Glyph("chevron.backward", "Close folder", size: 50, bg: .white.opacity(0.14)) {
                        folder = false
                    }
                }
            } else {
                HStack(spacing: 24) {
                    Button {
                        folder = true
                    } label: {
                        QuickGroup(size: 50, tools: tools, label: "Focus")
                    }.help("Focus")
                    icon(.notes)
                }
                HStack(spacing: 24) {
                    icon(.camera)
                    icon(.clipboard)
                }
            }
        }.animation(s.quick, value: folder)
    }
    func icon(_ t: Tool) -> some View {
        Button {
            s.route(t)
        } label: {
            Art(tool: t, size: 50)
        }.help(t.rawValue)
    }
}
struct ShelfWidget: View {
    @EnvironmentObject var s: Store
    @ObservedObject var p: Player
    @ObservedObject var t: FocusTimer
    @ObservedObject var sys: SystemInfo
    let tool: Tool
    let width: CGFloat
    var queue: Binding<Bool>? = nil
    let go: (Tool) -> Void
    var body: some View {
        Group {
            switch tool {
            case .music: MediaStrip(p: p, width: width, queue: queue)
            case .focus: FocusStrip(t: t, width: width)
            case .audio:
                VolumeView(output: sys.output, showLevel: true)
            default:
                Button {
                    go(tool)
                } label: {
                    tile.frame(width: width, height: 110, alignment: .leading)
                }
            }
        }.frame(width: width, height: 112)
    }
    @ViewBuilder var tile: some View {
        switch tool {
        case .files:
            VStack(alignment: .leading, spacing: 8) {
                Label("File Tray", systemImage: "tray.fill").font(.headline)
                if s.data.trays[0].items.isEmpty {
                    Text("Drop files here").foregroundStyle(.secondary)
                } else {
                    HStack(spacing: 5) {
                        ForEach(s.data.trays[0].items.prefix(max(1, Int(width / 46)))) { e in
                            Thumbnail(entry: e, side: 40)
                        }
                    }
                }
                Text("\(s.data.trays[0].items.count) items").font(.caption).foregroundStyle(.secondary)
            }
        case .notes, .clipboard:
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(tool.rawValue, systemImage: tool.icon).foregroundStyle(tool.tint)
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                }
                Text(
                    tool == .notes
                        ? (s.note.text.isEmpty ? "New note…" : s.note.text)
                        : (s.clips.first?.title ?? "Open history")
                ).multilineTextAlignment(.leading).lineLimit(4).font(.system(size: 13, weight: .medium))
                Spacer(minLength: 0)
            }
        case .calendar:
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    Text(Date().formatted(.dateTime.weekday(.abbreviated)).uppercased()).foregroundStyle(
                        Color.red)
                    Text(Date().formatted(.dateTime.day()))
                    Text("W\(Calendar.current.component(.weekOfYear,from:Date()))").foregroundStyle(
                        Color.red.opacity(0.6))
                }.font(.system(size: 11, weight: .bold))
                if sys.agenda.isEmpty {
                    Text(s.prefs.calendars ? "No upcoming events" : "Connect Calendar").font(.callout)
                        .foregroundStyle(.secondary).padding(.vertical, 8)
                } else {
                    ForEach(sys.agenda.prefix(3)) { item in
                        HStack(spacing: 5) {
                            Capsule().fill(item.color).frame(width: 3, height: 21)
                            VStack(alignment: .leading) {
                                Text(item.title).bold()
                                Text(item.start.formatted(date: .omitted, time: .shortened))
                            }
                            .lineLimit(1).font(.system(size: 10)).foregroundStyle(item.color)
                            Spacer(minLength: 0)
                        }.padding(.vertical, 2).background(
                            item.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 6))
                    }
                }
                Spacer(minLength: 0)
            }
        case .clock:
            TimelineView(.periodic(from: .now, by: 1)) { c in
                VStack(alignment: .leading, spacing: 6) {
                    Text(c.date.formatted(.dateTime.weekday(.wide))).foregroundStyle(.secondary)
                    Text(c.date.formatted(date: .omitted, time: .shortened)).font(
                        .system(size: 27, weight: .semibold, design: .rounded)
                    ).lineLimit(1).minimumScaleFactor(0.6)
                    Text(c.date.formatted(date: .abbreviated, time: .omitted)).font(.caption)
                }
            }
        case .stats:
            VStack(spacing: 18) {
                HStack {
                    Text("CPU").foregroundStyle(Color.iris)
                    Spacer()
                    Text("RAM").foregroundStyle(Color.sea)
                }
                StatsList(sys: sys)
            }
        default:
            VStack(spacing: 8) {
                Art(tool: tool, size: 56)
                Text(tool == .awake && s.awake ? "Allow sleep" : tool.rawValue).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
struct IconLibrary: View {
    @EnvironmentObject var s: Store
    @LocalState var second = false
    @LocalState var hovered: Tool?
    @LocalState var small = false
    @LocalState var list = false
    let first: [Tool] = [
        .music, .calendar, .audio, .notes, .focus, .camera, .clipboard, .stats, .launcher, .files,
    ]
    let more: [Tool] = [.memo, .capture, .ocr, .awake, .tasks, .ring, .record, .snap, .emoji, .settings]
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Glyph(
                    small ? "square.grid.2x2.fill" : "rectangle.grid.3x2.fill", "Change icon size", size: 29,
                    bg: .white.opacity(0.145)
                ) { small.toggle() }
                Glyph(
                    list ? "square.grid.2x2.fill" : "rectangle.3.group.fill", "Switch layout", size: 29,
                    bg: .white.opacity(0.145)
                ) { list.toggle() }
                Spacer()
                Glyph("arrow.left.arrow.right", "More widgets", size: 29, bg: .white.opacity(0.145)) {
                    second.toggle()
                }
            }
            let items = second ? more : first
            if list {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 4) {
                    ForEach(items) { t in
                        Button {
                            s.route(t)
                        } label: {
                            HStack {
                                Art(tool: t, size: 30)
                                Text(t.rawValue)
                                Spacer()
                            }.padding(.leading, 10).frame(height: 35)
                        }
                    }
                }
            } else {
                VStack(spacing: 13) {
                    ForEach(0..<2, id: \.self) { row in
                        HStack(spacing: 4) {
                            ForEach(items.dropFirst(row * 5).prefix(5)) { t in
                                Button {
                                    s.route(t)
                                } label: {
                                    VStack(spacing: 10) {
                                        Art(tool: t, size: small ? 42 : 56).scaleEffect(
                                            hovered == t && !s.reduce ? 1.065 : 1
                                        ).animation(s.quick, value: hovered)
                                        Text(t.rawValue).font(.system(size: 11, weight: .semibold)).lineLimit(
                                            1
                                        ).minimumScaleFactor(0.8)
                                    }.frame(maxWidth: .infinity).frame(height: 90)
                                }.onHover { hovered = $0 ? t : nil }.help(t.rawValue)
                            }
                        }
                    }
                }.id(second).transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }.animation(s.quick, value: second).animation(s.quick, value: small)
    }
}

// Keep the expansion spring separate from page changes and live activities.
struct ShelfMotion {
    let opening: Bool
    var speed: Double = 1

    var response: Double { (opening ? 0.40 : 0.36) / speed }
    var damping: Double { opening ? 0.47 : 0.46 }
    var animation: Animation {
        .spring(response: response, dampingFraction: damping, blendDuration: 0.055 / speed)
    }

    static let revealDelay = 0.09
    static let revealDuration = 0.16
    static let dismissDuration = 0.15
    static let hideDuration = 0.46
    static let splitDelay = 0.20
    static let splitResponse = 0.37
    static let splitDamping = 0.38

    // Compress only the undershoot. A full spring excursion can exceed the
    // height of the closed shelf, especially on a display without a camera.
    static func bounded(_ length: CGFloat, compact: CGFloat) -> CGFloat {
        guard length < compact else { return length }
        let travel = compact * 0.28
        return compact - travel * (compact - length) / (travel + compact - length)
    }
}

// Keep the transform alive across insertion and removal. SwiftUI drives this
// progress with the same spring and reversal as the outer frame.
struct ShelfContentBounce: AnimatableModifier {
    var animatableData: CGFloat
    #if VERIFY
        var measure: ((CGFloat) -> Void)? = nil
    #endif

    func body(content: Content) -> some View {
        let scale = 0.48 + 0.52 * animatableData
        #if VERIFY
            let _ = measure?(scale)
        #endif
        return content.scaleEffect(scale, anchor: UnitPoint(x: 0.5, y: -0.24))
    }
}

private struct ShelfFrame: ViewModifier, Animatable {
    var animatableData: AnimatablePair<CGFloat, CGFloat>
    let compact: CGSize
    let maxWidth: CGFloat
    let cutoutHeight: CGFloat

    func body(content: Content) -> some View {
        let width = ShelfMotion.bounded(animatableData.first, compact: compact.width)
        let height = ShelfMotion.bounded(animatableData.second, compact: compact.height)
        content.frame(width: min(width, maxWidth), height: max(cutoutHeight, height), alignment: .top)
    }
}

struct IslandView: View {
    @EnvironmentObject var s: Store
    @ObservedObject var model: IslandState
    @ObservedObject var p: Player
    @ObservedObject var timer: FocusTimer
    @ObservedObject var sys: SystemInfo
    @Namespace private var tabs
    var editor = false
    var open: Bool { model.expanded }
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    var solidShelf: Bool {
        s.prefs.solidGlass == true || reduceTransparency || contrast == .increased
    }
    var shape: IslandShape { IslandShape(pill: model.pill) }
    var playerOnly: Bool { s.prefs.playerOnly }
    func pageWidth(_ page: Page) -> CGFloat { model.span(for: page, compact: playerOnly) }
    func pageHeight(_ page: Page) -> CGFloat { model.height(for: page, compact: playerOnly) }
    var compactSize: CGSize {
        activity.primary == .quiet ? model.idleTarget :
            CGSize(width: activity.width, height: model.bar + model.hoverLift)
    }
    var currentWidth: CGFloat {
        if open { return pageWidth(model.page) }
        return compactSize.width
    }
    var currentHeight: CGFloat {
        if open { return pageHeight(model.page) }
        return compactSize.height
    }
    var quick: Bool { s.prefs.quickIcons == true && s.prefs.home.count <= 2 && model.width > 575 }
    #if VERIFY
        var sample: MotionSample? = nil
        var measureContent: ((CGFloat) -> Void)? = nil
        var measureShelf: ((CGSize, Animation?) -> Void)? = nil
    #endif
    var body: some View {
        shelfContent.environment(\.reducedPressMotion, s.reduce).environment(\.shelfControls, true)
    }
    @ViewBuilder private var shelfContent: some View {
        if editor {
            pageContent(.home).padding(.bottom, 4)
                .frame(
                    width: pageWidth(.home) - (model.pill ? 0 : 44),
                    height: pageHeight(.home) - model.bar + 8, alignment: .bottom
                ).clipped()
                .background(Color.black, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .knotchStyle()
        } else {
            #if VERIFY
                if let sample { preview(sample) } else { live }
            #else
                live
            #endif
        }
    }
    var live: some View {
        let hidden = !open && activity.primary == .quiet
        // Keep the same frame alive at both ends so a hover reversal retargets
        // the in-flight spring instead of inserting a fully expanded shelf.
        let fade: Animation? = s.reduce ? nil : hidden
            ? .easeIn(duration: ShelfMotion.hideDuration / s.prefs.speed)
            : .easeOut(duration: 0.09 / s.prefs.speed)
        return ZStack(alignment: .top) {
            visibleShelf
                .opacity(hidden ? 0 : 1)
                .animation(fade, value: hidden)
                .allowsHitTesting(!hidden)
                .accessibilityHidden(hidden)
            if hidden {
                Color.clear.frame(width: model.idleTarget.width, height: model.idleTarget.height)
                    .contentShape(Rectangle())
                    .onTapGesture { model.select(s.prefs.startPage) }
                    .accessibilityLabel("Open shelf")
            }
        }
        .frame(width: model.width + 48, height: model.windowHeight, alignment: .top)
        .onChange(of: hidden) { _, _ in model.refreshPointer() }
        .onChange(of: activity.extras) { _, _ in model.refreshPointer() }
    }
    private var expansion: Animation? {
        s.reduce ? nil : ShelfMotion(opening: open, speed: s.prefs.speed).animation
    }
    private var entrance: AnyTransition {
        if s.reduce { return .opacity.animation(.linear(duration: 0.08)) }
        let speed = s.prefs.speed
        return .opacity
            .animation(.easeOut(duration: ShelfMotion.revealDuration / speed).delay(ShelfMotion.revealDelay / speed))
    }
    private var dismissal: AnyTransition {
        .opacity.animation(.easeIn(duration: ShelfMotion.dismissDuration / s.prefs.speed))
    }
    private var tileTransition: AnyTransition {
        guard !s.reduce else { return .opacity }
        let merged = AnyTransition.offset(x: activity.tileSide, y: 0)
            .combined(with: .scale(scale: 0.55)).combined(with: .opacity)
        return .asymmetric(
            insertion: merged.animation(
                .spring(response: ShelfMotion.splitResponse / s.prefs.speed, dampingFraction: ShelfMotion.splitDamping)
                    .delay(ShelfMotion.splitDelay / s.prefs.speed)),
            removal: merged.animation(.easeIn(duration: 0.11 / s.prefs.speed)))
    }
    private var visibleShelf: some View {
        ZStack(alignment: .top) {
            ZStack(alignment: .top) {
                Glass(solid: !open || solidShelf)
                ZStack(alignment: .top) {
                    if open {
                        ZStack(alignment: .top) {
                            pageContent(model.page).id(model.page)
                                .transition(.asymmetric(
                                    insertion: .opacity.combined(with: .scale(scale: 0.96, anchor: .top)),
                                    removal: .opacity))
                        }.animation(s.quick, value: model.page)
                            .transition(.asymmetric(insertion: entrance, removal: dismissal))
                    }
                }
                #if VERIFY
                .modifier(ShelfContentBounce(animatableData: open ? 1 : 0, measure: measureContent))
                #else
                .modifier(ShelfContentBounce(animatableData: open ? 1 : 0))
                #endif
                .allowsHitTesting(open)
                // Move the compact row vertically so the camera clearance never narrows.
                ZStack(alignment: .top) {
                    if !open && activity.primary != .quiet {
                        idle.frame(height: model.bar).transition(.asymmetric(
                            insertion: .opacity.animation(s.reduce ? nil : .easeOut(duration: 0.10 / s.prefs.speed)
                                .delay(0.17 / s.prefs.speed)),
                            removal: .opacity.animation(.easeOut(duration: 0.07 / s.prefs.speed))))
                    }
                }
                .offset(y: open ? 9 : 0)
                .allowsHitTesting(!open)
            }.modifier(ShelfFrame(
                animatableData: AnimatablePair(currentWidth, currentHeight),
                compact: CGSize(width: min(model.idleTarget.width, compactSize.width), height: compactSize.height),
                maxWidth: model.width + 24, cutoutHeight: model.cutoutSize.height))
                #if VERIFY
                .background {
                    if let measureShelf {
                        GeometryReader { proxy in
                            Color.clear.onChange(of: proxy.size, initial: true) { _, size in measureShelf(size, nil) }
                        }
                    }
                }
                .transaction { transaction in
                    measureShelf?(CGSize(width: currentWidth, height: currentHeight), transaction.animation)
                }
                #endif
                .clipShape(shape)
                .overlay(
                    shape.stroke(
                        model.targeted ? Color.white : Color.white.opacity(open ? 0.13 : 0.04),
                        lineWidth: model.targeted ? 2 : 0.8
                    ).allowsHitTesting(false)
                )
                .contentShape(shape)
                .scaleEffect(model.targeted && !s.reduce ? 1.022 : 1, anchor: .top)
                .animation(s.quick, value: model.targeted)
                .contextMenu {
                    Button(model.pinned ? "Unpin shelf" : "Pin shelf") {
                        model.pinned.toggle()
                        if !open { model.select(.home) }
                    }
                    Button("Command Center") { s.route(.center) }
                    Button("Edit shelf…") {
                        s.editShelf = true
                        s.route(.settings)
                    }
                    Button("Settings…") { s.route(.settings) }
                    Button("Close shelf") { model.closeAction() }
                }
                .shadow(color: .black.opacity(open ? 0.30 : 0.10), radius: open ? 14 : 3, y: open ? 6 : 1)
            if !open, let item = activity.tile {
                activityTile(item)
                    .offset(x: activity.tileRect.midX, y: activity.tileRect.minY)
                    .transition(tileTransition)
                    .zIndex(-1)
            }
            if !open && activity.extraWidth > 0 {
                companions
                    .offset(
                        x: activity.width / 2 + activity.extraWidth / 2 + 3, y: max(0, (model.bar - 30) / 2)
                    )
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.85, anchor: .leading)),
                        removal: .identity))
            }
            ZStack {
                if open {
                    dock.transition(.asymmetric(
                        insertion: entrance, removal: dismissal))
                }
            }
            .scaleEffect(open ? 1 : 0.64)
            .offset(y: currentHeight + model.dockGap)
            .allowsHitTesting(open)
        }
        .animation(expansion, value: open).animation(s.quick, value: model.page)
        .animation(s.reduce ? nil : s.spring, value: model.upNext)
        .animation(s.quick, value: playerOnly).animation(s.quick, value: model.over).animation(
            s.spring, value: activity
        )
        .padding(.top, model.top)
        .frame(width: model.width + 48, height: model.windowHeight, alignment: .top)
        .knotchStyle()
    }
    var dock: some View {
        HStack(spacing: 3) {
            ForEach(Page.allCases) { page in
                if page == .clipboard {
                    Capsule().fill(.white.opacity(0.23)).frame(width: 1, height: 14).padding(.horizontal, 2)
                }
                Button {
                    if page == model.page && page == .home { model.closeAction() } else { model.page = page }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: page.icon).font(.system(size: 11, weight: .semibold))
                    }
                    .padding(.horizontal, 9).frame(minWidth: 30, minHeight: 23)
                    .foregroundStyle(.white.opacity(model.page == page ? 1 : 0.62))
                    .background {
                        if model.page == page {
                            Capsule().fill(.white.opacity(0.19)).matchedGeometryEffect(id: "tab", in: tabs)
                        }
                    }
                }.help(page == .tray ? "File Tray · " + String(s.data.trays[0].items.count) : page.rawValue)
                    .accessibilityLabel(page.rawValue)
            }
            Glyph("archivebox.fill", "Floating tray", color: .white.opacity(0.67), size: 24) {
                s.route(.floating)
            }
        }.padding(3).background(GlassPill(solid: solidShelf)).shadow(
            color: .black.opacity(0.17), radius: 6, y: 3
        )
        .contextMenu {
            Button(model.pinned ? "Unpin shelf" : "Pin shelf") { model.pinned.toggle() }
            Button("Edit shelf…") {
                s.editShelf = true
                s.route(.settings)
            }
            Button("Settings…") { s.route(.settings) }
            Button("Close") { model.closeAction() }
        }
    }
    func weight(_ tool: Tool) -> CGFloat {
        let wide = (s.prefs.size[tool.rawValue] ?? (tool == .music ? 2 : 1)) == 2
        return wide ? (s.prefs.home.count < 3 ? 1.56 : 1.14) : 1
    }
    @ViewBuilder func pageContent(_ page: Page) -> some View {
        let w = pageWidth(page) - (model.pill ? 32 : 76)
        let h = pageHeight(page)
        switch page {
        case .home where playerOnly:
            VStack(spacing: 6) {
                MediaStrip(p: p, width: w, compact: true, queue: $model.upNext)
                if model.upNext { nextTracks }
            }.padding(.top, model.bar + 2).frame(width: w, height: h, alignment: .top)
        case .home:
            let items = s.prefs.home
            let total = items.reduce(0) { $0 + weight($1) }
            let available = w - CGFloat(items.count - 1) * 21 - (quick ? 149 : 0)
            HStack(spacing: 10) {
                ForEach(items) { tool in
                    let width = floor(available * weight(tool) / max(1, total))
                    ShelfWidget(p: p, t: timer, sys: sys, tool: tool, width: width, queue: $model.upNext) { t in
                        if t == .files { model.page = .tray } else { s.route(t) }
                    }
                    if tool != items.last { separator }
                }
                if quick {
                    separator
                    ShortcutsBlock().frame(width: 128)
                }
            }.frame(width: w, height: 112).padding(.top, model.bar + 3)
                .frame(height: h, alignment: .top)
                .overlay(alignment: .bottom) {
                    if model.upNext { nextTracks.padding(.bottom, 8) }
                }
        case .tray:
            TrayPanel(id: s.main, compact: true).frame(width: w, height: h - 28).padding(.top, 14)
        case .clipboard:
            ClipRibbon(compact: true).frame(width: w, height: h - 26).padding(.top, 12)
        case .widgets:
            IconLibrary().frame(width: w, height: h - 28, alignment: .top).padding(.top, 14)
        }
    }
    private var nextTracks: some View {
        UpNext(player: p)
            .frame(height: playerOnly ? 109 : 102)
            .transition(.opacity.combined(with: .offset(y: s.reduce ? 0 : -5)))
    }
    var separator: some View { Capsule().fill(.white.opacity(0.16)).frame(width: 1, height: 84) }
    var idle: some View {
        ActivityStrip(p: p, timer: timer, sys: sys, layout: activity, safe: model.safeWidth)
            .onTapGesture {
                switch activity.primary {
                case .screen: s.route(.record)
                case .voice: s.route(.memo)
                case .song: model.select(.home)
                default: model.select(s.prefs.startPage)
                }
            }
    }
}

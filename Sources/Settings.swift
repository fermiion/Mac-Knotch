import ServiceManagement
import SwiftUI

enum SectionName: String, CaseIterable {
    case overview = "Live Activities"
    case general = "General"
    case shelf = "Home widgets"
    case command = "Command Center"
    case file = "File Tray"
    case clipboard = "Clipboard"
    case integration = "Media & tools"
    case keys = "Shortcuts"
    var tool: Tool {
        switch self {
        case .overview, .general: .settings
        case .shelf: .home
        case .command: .center
        case .file: .files
        case .clipboard: .clipboard
        case .integration: .music
        case .keys: .launcher
        }
    }
    var symbol: String { self == .keys ? "command" : tool.icon }
}
struct SettingsView: View {
    @EnvironmentObject var s: Store
    @LocalState var tab: SectionName = .overview
    @LocalState var login = SMAppService.mainApp.status == .enabled
    @LocalState var confirm = false
    @LocalState var pendingLimit: Int?
    var body: some View {
        Group {
            if tab == .shelf {
                ShelfEditor { tab = .general }
            } else {
                settings
            }
        }.onChange(of: s.destination, initial: true) { _, section in
            if let section {
                tab = section
                s.destination = nil
            }
        }.environment(\.reducedPressMotion, s.reduce)
            .onChange(of: s.editShelf, initial: true) { _, edit in
                if edit {
                    tab = .shelf
                    s.editShelf = false
                }
            }
    }
    var settings: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 10) {
                    Emblem(side: 37)
                    VStack(alignment: .leading) {
                        Text("Mac Knotch").font(.system(size: 18, weight: .bold)).lineLimit(1)
                        if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                            Text("Version \(version)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }.padding(.bottom, 25).padding(.leading, 8)
                ForEach(SectionName.allCases, id: \.self) { section in
                    Button {
                        tab = section
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: section == .overview ? "waveform" : section.symbol)
                                .font(.system(size: 15, weight: .medium))
                                .frame(width: 20)
                                .foregroundStyle(tab == section ? Color.apricot : .white.opacity(0.70))
                            Text(section.rawValue).lineLimit(1)
                                .fontWeight(tab == section ? .semibold : .regular)
                            Spacer()
                        }.padding(.horizontal, 10).frame(height: 36).background(
                            Color.white.opacity(tab == section ? 0.105 : 0),
                            in: RoundedRectangle(cornerRadius: 11))
                    }
                }
                Spacer()
                Pill("Open shelf", "chevron.up", tint: .white) { s.route(.home) }
                Button {
                    NSApp.terminate(nil)
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "power").foregroundStyle(.secondary)
                        Text("Quit Mac Knotch")
                        Spacer(minLength: 0)
                        Text("⌘Q").foregroundStyle(.secondary)
                    }.padding(.horizontal, 10).frame(height: 34).contentShape(Rectangle())
                }.help("Quit Mac Knotch and close the shelf")
            }.padding(10).padding(.vertical, 8).frame(width: 203)
                .background(
                    GlassSurface(
                        shape: RoundedRectangle(cornerRadius: 22, style: .continuous),
                        solid: s.prefs.solidGlass == true)
                )
                .padding(.leading, 12).padding(.vertical, 12)
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text(tab.rawValue).font(.system(size: 23, weight: .bold))
                    Spacer()
                    if tab == .overview {
                        Button {
                            s.previewActivity()
                        } label: {
                            Label(s.trialUntil == nil ? "Test notch" : "Testing…", systemImage: "waveform")
                                .font(.system(size: 12, weight: .medium))
                                .padding(.horizontal, 13).frame(height: 30)
                                .background(
                                    GlassSurface(
                                        shape: Capsule(), solid: s.prefs.solidGlass == true,
                                        interactive: !s.reduce)
                                )
                                .contentShape(Capsule())
                        }
                    }
                }
                GeometryReader { bounds in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 17) {
                            switch tab {
                            case .overview:
                                ActivityOverview(
                                    player: s.player, timer: s.timer, sys: s.system,
                                    compact: bounds.size.height < 530)
                            case .general: general
                            case .file: files
                            case .clipboard: clipboard
                            case .integration: tools
                            case .shelf: EmptyView()
                            case .command: LayoutEditor(home: false)
                            case .keys: KeyEditor()
                            }
                        }.padding(.trailing, 9).padding(.bottom, 15).frame(
                            maxWidth: .infinity, alignment: .leading)
                    }.id(tab)
                }
            }.padding(27)
        }.toggleStyle(.switch).controlSize(.small)
            .alert("Delete stored clipboard history?", isPresented: $confirm) {
                Button("Delete", role: .destructive) { s.clipboard.persistence(false) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Current entries remain in memory until you quit Mac Knotch.")
            }
    }
    func slide(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>, _ unit: String)
        -> some View
    {
        HStack {
            Text(title).frame(width: 119, alignment: .leading)
            Slider(value: value, in: range, step: 0.05)
            Text(String(format: "%.2f", value.wrappedValue) + unit).monospacedDigit().frame(
                width: 55, alignment: .trailing)
        }
    }
    @ViewBuilder var general: some View {
        UpdateSettings()
        Divider()
        Text(
            "Hover or click at the top of a display. Swipe sideways to switch pages, swipe up to close or pin the shelf to keep it open."
        ).foregroundStyle(.secondary).lineSpacing(3)
        Cap("Top of screen", .iris)
        Picker("Shape", selection: $s.prefs.shape) {
            ForEach(IslandMode.allCases, id: \.self) { Text($0.rawValue) }
        }.pickerStyle(.segmented)
            .onChange(of: s.prefs.shape) { _, _ in s.configChanged() }
        Picker("Start page", selection: $s.prefs.startPage) {
            ForEach(Page.allCases) { Text($0.rawValue).tag($0) }
        }.pickerStyle(.segmented)
        Toggle("Show on every display", isOn: $s.prefs.allDisplays).onChange(of: s.prefs.allDisplays) {
            _, _ in s.configChanged()
        }
        Toggle("Open on hover", isOn: $s.prefs.hover)
        slide("Hover delay", $s.prefs.delay, 0...1.2, "s").disabled(!s.prefs.hover)
        slide("Close delay", $s.prefs.closeDelay, 0.15...2.0, "s")
        Divider()
        Cap("Motion", .iris)
        slide("Animation speed", $s.prefs.speed, 0.6...1.6, "×")
        Toggle(
            "Glass effects",
            isOn: Binding(get: { s.prefs.solidGlass != true }, set: { s.prefs.solidGlass = !$0 }))
        Toggle("Reduce motion", isOn: $s.prefs.reducedMotion)
        Toggle("Show volume, power and Caps Lock alerts", isOn: $s.prefs.hud)
        Divider()
        Toggle(
            "Open at login",
            isOn: Binding(
                get: { login },
                set: { on in
                    do {
                        if on {
                            try SMAppService.mainApp.register()
                        } else {
                            try SMAppService.mainApp.unregister()
                        }
                        login = SMAppService.mainApp.status == .enabled
                        if SMAppService.mainApp.status == .requiresApproval {
                            SMAppService.openSystemSettingsLoginItems()
                        }
                    } catch { s.problem(error) }
                }))

    }
    @ViewBuilder var files: some View {
        Toggle("Shake a drag to show the floating tray", isOn: $s.prefs.jiggle)
        Toggle("Remove unpinned items after dragging out", isOn: $s.prefs.hideAfterDrag)
        Text(
            "Drag operations copy. Removing a tray item leaves the original in place. Double-click to open, or right-click for sharing, Quick Look and Transform."
        ).foregroundStyle(.secondary).lineSpacing(4)
        Divider()
        Cap("Watch a folder", .sky)
        Text(
            s.prefs.directory.isEmpty
                ? "New files in a selected folder will appear in your tray." : s.prefs.directory
        ).foregroundStyle(.secondary).textSelection(.enabled)
        HStack {
            Pill("Choose folder", "folder") { s.files.chooseWatch() }
            if !s.prefs.directory.isEmpty {
                Pill("Stop", "xmark", tint: .rose) {
                    s.prefs.directory = ""
                    s.files.watch()
                }
            }
        }
        Divider()
        Cap("Trays", .sky)
        ForEach(s.data.trays) { tray in
            HStack {
                Text(tray.name)
                Spacer()
                Text("\(tray.items.count)").foregroundStyle(.secondary)
                Pill("Show", "arrow.up.right") { s.openTray(tray.id) }
            }
        }
        Pill("New floating tray", "plus") { s.newTray() }
        Pill("Show generated files", "folder") {
            try? FileManager.default.createDirectory(at: s.files.exports, withIntermediateDirectories: true)
            NSWorkspace.shared.open(s.files.exports)
        }
    }
    @ViewBuilder var clipboard: some View {
        Toggle("Record clipboard history", isOn: $s.prefs.clipboard).onChange(of: s.prefs.clipboard) { _, _ in
            s.clipboard.monitor()
        }
        Text(
            "History skips concealed, temporary and automatically generated items. Apps can copy sensitive text without marking it. Add exclusions below."
        ).foregroundStyle(.secondary).lineSpacing(4)
        if s.prefs.pendingClipDeletion == true {
            Text("Saving stopped, but the old encrypted history could not be deleted.").foregroundStyle(
                .secondary)
            Button("Retry deletion") { s.clipboard.persistence(false) }
        } else {
            Toggle(
                "Keep encrypted history after quitting",
                isOn: Binding(
                    get: { s.prefs.savedClips },
                    set: { if $0 { s.clipboard.persistence(true) } else { confirm = true } }))
        }
        Text(
            "History uses memory by default. Saving history uses AES-GCM with a key in Keychain. Notes and tray items are saved separately as ordinary files."
        ).foregroundStyle(.secondary).lineSpacing(4)
        Picker(
            "History limit",
            selection: Binding(
                get: { s.prefs.capacity },
                set: { value in
                    if s.clipboard.limited(s.clips, capacity: value).count < s.clips.count {
                        pendingLimit = value
                    } else {
                        s.clipboard.setLimit(value)
                    }
                })
        ) {
            ForEach([25, 50, 100, 250, 500], id: \.self) { Text("\($0) items").tag($0) }
        }.frame(maxWidth: 260)
            .alert(
                "Remove older clipboard items?",
                isPresented: Binding(
                    get: { pendingLimit != nil }, set: { if !$0 { pendingLimit = nil } }
                ), presenting: pendingLimit
            ) { limit in
                Button("Apply limit", role: .destructive) { s.clipboard.setLimit(limit) }
                Button("Cancel", role: .cancel) {}
            } message: { limit in
                Text("Keep up to \(limit) items. Pinned items always stay, even above the limit.")
            }
        Text("Pinned items count toward the limit and are never removed automatically.").font(.caption)
            .foregroundStyle(.secondary)
        Divider()
        Cap("Excluded apps", .sea)
        Text(
            "Use app names or bundle identifiers. Detection is best effort. Copies during app switches may be skipped."
        ).foregroundStyle(.secondary)
        TextField("Comma-separated application names", text: $s.prefs.excluded).textFieldStyle(.roundedBorder)
        Pill("Open history", "clipboard") { s.route(.clipboard) }
    }
    @ViewBuilder var tools: some View {
        Cap("Now playing", .rose)
        PlaybackSettings(player: s.player)
        Toggle("Offer direct Music and Spotify controls", isOn: $s.prefs.externalMedia)
            .onChange(of: s.prefs.externalMedia) { _, enabled in
                if !enabled && s.player.manual {
                    s.player.select(s.prefs.automaticMedia == false ? "Local" : "Auto")
                }
            }
        Text(
            "Auto follows the player that shares playback with macOS. For direct control, select Music or Spotify in Now Playing and allow Automation. Local tracks can use matching .lrc lyric files."
        )
        .foregroundStyle(.secondary).lineSpacing(3)
        Toggle("Read YouTube playlists in Up Next", isOn: Binding(
            get: { s.prefs.youtubePlaylist == true },
            set: { enabled in
                s.prefs.youtubePlaylist = enabled
                if enabled, let track = s.player.sample,
                   YouTubePlaylist.supports(bundle: track.bundle, name: s.player.application) {
                    YouTubePlaylist.requestAccess(for: track.bundle)
                }
            }))
        Text("When the player shares no queue, use Accessibility to read playlist links in the active YouTube window. Titles stay on this Mac.")
            .font(.caption).foregroundStyle(.secondary)
        Pill("Open Now Playing", "play.circle.fill", tint: .sky) { s.route(.music) }
        Divider()
        Cap("Calendar", .sky)
        Toggle(
            "Show upcoming events",
            isOn: Binding(
                get: { s.prefs.calendars },
                set: {
                    if $0 {
                        s.system.enableCalendar(s)
                    } else {
                        s.prefs.calendars = false
                        s.system.agenda = []
                    }
                }))
        Divider()
        Cap("Pomodoro", .apricot)
        Stepper("Focus · \(s.prefs.focusMinutes) minutes", value: $s.prefs.focusMinutes, in: 1...120)
        Stepper("Break · \(s.prefs.breakMinutes) minutes", value: $s.prefs.breakMinutes, in: 1...60)
        Pill("Apply and reset", "arrow.clockwise", tint: .apricot) { s.timer.reset(s.prefs.focusMinutes) }
    }
}
struct LayoutEditor: View {
    @EnvironmentObject var s: Store
    let home: Bool
    @LocalState var dragging: Tool?
    var list: [Tool] { home ? s.prefs.home : s.prefs.tiles }
    var options: [Tool] { home ? Tool.available : Tool.tiles }
    var presets: [(String, [Tool])] { home ? Tool.presets : Tool.layouts }
    func save(_ items: [Tool]) { if home { s.prefs.home = items } else { s.prefs.tiles = items } }
    func move(_ index: Int, _ target: Int) {
        var copy = list
        guard copy.indices.contains(index), copy.indices.contains(target) else { return }
        let t = copy.remove(at: index)
        copy.insert(t, at: target)
        save(copy)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if home {
                Toggle(
                    "Quick icons alongside one or two widgets",
                    isOn: Binding(get: { s.prefs.quickIcons == true }, set: { s.prefs.quickIcons = $0 }))
            }
            Cap("Presets", .iris)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 8) {
                ForEach(presets.indices, id: \.self) { i in
                    let p = presets[i]
                    Button {
                        if home { s.prefs.applyHomePreset(p.1) } else { save(p.1) }
                    } label: {
                        Text(p.0).font(.caption.bold()).frame(maxWidth: .infinity).frame(height: 32)
                            .foregroundStyle(p.1 == list ? Color.iris : .white).plate(
                                10, p.1 == list ? .iris : .white)
                    }
                }
            }
            Text(
                home
                    ? "Choose up to four widgets. Drag rows to reorder them."
                    : "Drag to reorder tiles, or add controls below."
            ).font(.caption).foregroundStyle(.secondary)
            ForEach(list, id: \.self) { tool in
                let i = list.firstIndex(of: tool) ?? 0
                HStack {
                    Image(systemName: "line.3.horizontal").foregroundStyle(.secondary)
                    Art(tool: tool, size: 27)
                    Text(tool.rawValue)
                    Spacer()
                    if home {
                        Button(
                            (s.prefs.size[tool.rawValue] ?? (tool == .music ? 2 : 1)) == 2
                                ? "Wide" : "Regular"
                        ) {
                            let v = s.prefs.size[tool.rawValue] ?? (tool == .music ? 2 : 1)
                            s.prefs.size[tool.rawValue] = v == 2 ? 1 : 2
                        }.font(.caption).foregroundStyle(Color.iris)
                    }
                    Glyph("chevron.up", "Move up", size: 23) { move(i, i - 1) }.disabled(i == 0)
                    Glyph("chevron.down", "Move down", size: 23) { move(i, i + 1) }.disabled(
                        i == list.count - 1)
                    Glyph("minus.circle", "Remove", color: .rose, size: 24) {
                        save(list.filter { $0 != tool })
                    }.disabled(list.count < 2)
                }.padding(.horizontal, 10).frame(height: 39).plate(12).onDrag {
                    dragging = tool
                    return NSItemProvider(object: tool.rawValue as NSString)
                }
                .dropDestination(for: String.self) { names, _ in
                    guard let dragging, names.first == dragging.rawValue,
                        let index = list.firstIndex(of: dragging)
                    else { return false }
                    move(index, i)
                    self.dragging = nil
                    return true
                }
            }
            if !home || list.count < 4 {
                Cap("Add", .iris)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(options.filter { !list.contains($0) }) { t in
                        Button {
                            save(list + [t])
                        } label: {
                            HStack {
                                Art(tool: t, size: 26)
                                Text(t.rawValue).lineLimit(1)
                                Spacer()
                                Image(systemName: "plus").foregroundStyle(.secondary)
                            }.padding(9).plate(11)
                        }
                    }
                }
            }
        }.animation(s.quick, value: list)
    }
}

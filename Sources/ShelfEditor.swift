import SwiftUI

struct ShelfEditor: View {
    @EnvironmentObject var s: Store
    @LocalState var initial: Preferences?
    @LocalState var group = "All"
    @LocalState var query = ""
    @LocalState var details = false
    @LocalState var preview = IslandState()
    @LocalState var dragging: Tool?
    let finish: () -> Void
    let sections = ["All", "Productivity", "System", "Media"]
    var chosen: [Tool] { s.prefs.home }
    var visible: [Tool] {
        Tool.available.filter { t in
            let category =
                switch t {
                case .music, .audio, .camera, .memo: "Media"
                case .stats, .clock, .awake, .capture, .launcher: "System"
                default: "Productivity"
                }
            return (group == "All" || group == category)
                && (query.isEmpty || t.rawValue.localizedCaseInsensitiveContains(query))
        }
    }
    func choose(_ tool: Tool) {
        if chosen.contains(tool) {
            if chosen.count > 1 { s.prefs.home = chosen.filter { $0 != tool } }
        } else if chosen.count < 4 {
            s.prefs.home.append(tool)
        }
    }
    func restore() {
        if let initial {
            s.prefs.home = initial.home
            s.prefs.size = initial.size
            s.prefs.quickIcons = initial.quickIcons
        }
        finish()
    }
    func place(_ t: Tool, before index: Int) {
        guard Tool.available.contains(t) else { return }
        var order = chosen.filter { $0 != t }
        guard order.count < 4 else { return }
        order.insert(t, at: min(index, order.count))
        s.prefs.home = order
    }
    var body: some View {
        VStack(spacing: 12) {
            toolbar
            livePreview
            active
            if details {
                ScrollView { LayoutEditor(home: true).padding(.trailing, 7) }
            } else {
                filters
                if visible.isEmpty {
                    Blank(
                        icon: "magnifyingglass", title: "No widgets found",
                        subtitle: "Try a different name or category.")
                } else {
                    ScrollView {
                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4),
                            spacing: 11
                        ) {
                            ForEach(visible) { tool in card(tool) }
                        }.padding(.bottom, 4)
                    }
                }
            }
        }.padding(19)
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.055, green: 0.057, blue: 0.116), Color(white: 0.043),
                        Color(red: 0.08, green: 0.08, blue: 0.19),
                    ], startPoint: .topTrailing, endPoint: .bottomLeading)
            )
            .onAppear { if initial == nil { initial = s.prefs } }
            .animation(s.quick, value: chosen)
            .animation(s.quick, value: details)
    }
    var toolbar: some View {
        HStack(spacing: 7) {
            HStack(spacing: 3) {
                Button("Gallery") { details = false }.padding(.horizontal, 12).frame(height: 24).background(
                    .white.opacity(details ? 0 : 0.14), in: Capsule())
                Button("Layout") { details = true }.padding(.horizontal, 12).frame(height: 24).background(
                    .white.opacity(details ? 0.14 : 0), in: Capsule())
            }.padding(3).background(.white.opacity(0.1), in: Capsule())
            Menu {
                ForEach(Tool.presets.indices, id: \.self) { i in
                    Button(Tool.presets[i].0) {
                        s.prefs.applyHomePreset(Tool.presets[i].1)
                    }
                }
            } label: {
                Text("Presets")
            }.menuStyle(.borderlessButton).fixedSize().tint(.white).padding(.horizontal, 9).frame(height: 28)
                .background(.white.opacity(0.11), in: Capsule())
            Button("Reset") {
                s.prefs.applyHomePreset(Tool.presets[0].1)
            }
            .padding(.horizontal, 12).frame(height: 28).background(.white.opacity(0.11), in: Capsule())
            Spacer()
            Button("Cancel") { restore() }.padding(.horizontal, 12).frame(height: 28).background(
                .white.opacity(0.11), in: Capsule())
            Button("Done") { finish() }.padding(.horizontal, 14).frame(height: 28).background(
                Color.indigo, in: Capsule())
        }.font(.system(size: 12, weight: .semibold))
    }
    var livePreview: some View {
        ZStack {
            KnotchBackdrop()
            IslandView(model: preview, p: s.player, timer: s.timer, sys: s.system, editor: true)
                .allowsHitTesting(false)
                .scaleEffect(0.87)
                .frame(width: 640, height: 129)
        }.frame(height: 148)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(.white.opacity(0.13))
            )
            .dropDestination(for: String.self) { names, _ in
                guard let dragging, names.first == dragging.rawValue else { return false }
                place(dragging, before: chosen.count)
                self.dragging = nil
                return true
            }
    }
    var active: some View {
        HStack(spacing: 6) {
            ForEach(chosen) { t in
                HStack(spacing: 5) {
                    Image(systemName: "line.3.horizontal").foregroundStyle(.secondary)
                    Text(t.rawValue).lineLimit(1)
                    if chosen.count > 1 { Glyph("xmark", "Remove " + t.rawValue, size: 17) { choose(t) } }
                }.font(.system(size: 10.5, weight: .medium))
                    .padding(.horizontal, 8).frame(height: 26).background(.white.opacity(0.09), in: Capsule())
                    .onDrag {
                        dragging = t
                        return NSItemProvider(object: t.rawValue as NSString)
                    }
                    .dropDestination(for: String.self) { names, _ in
                        guard let dragging, names.first == dragging.rawValue,
                            let index = chosen.firstIndex(of: t)
                        else { return false }
                        place(dragging, before: index)
                        self.dragging = nil
                        return true
                    }.help("Drag to reorder")
            }
            Spacer(minLength: 0)
            if chosen.count <= 2 {
                Toggle(
                    "Quick icons",
                    isOn: Binding(get: { s.prefs.quickIcons == true }, set: { s.prefs.quickIcons = $0 })
                ).toggleStyle(.switch).controlSize(.small).font(.caption)
            }
        }
    }
    var filters: some View {
        HStack {
            HStack(spacing: 2) {
                ForEach(sections, id: \.self) { name in
                    Button(name) { group = name }.padding(.horizontal, 12).frame(height: 24)
                        .background(.white.opacity(group == name ? 0.16 : 0), in: Capsule())
                }
            }.font(.system(size: 11, weight: .semibold)).padding(3).background(
                .white.opacity(0.08), in: Capsule())
            Spacer()
            HStack {
                Image(systemName: "magnifyingglass").opacity(0.62)
                TextField("Search widgets", text: $query).textFieldStyle(.plain)
            }
            .font(.system(size: 12)).padding(.horizontal, 11).frame(width: 191, height: 29).background(
                .white.opacity(0.09), in: Capsule())
        }
    }
    func card(_ tool: Tool) -> some View {
        let selected = chosen.contains(tool)
        let enabled = selected ? chosen.count > 1 : chosen.count < 4
        return Button {
            choose(tool)
        } label: {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Art(tool: tool, size: 24)
                    Text(tool.rawValue).lineLimit(1).font(.system(size: 11, weight: .semibold))
                        .minimumScaleFactor(0.81)
                    Spacer(minLength: 0)
                    Image(systemName: selected ? "checkmark" : "plus").foregroundStyle(
                        selected ? Color.iris : .secondary
                    ).font(.system(size: 11, weight: .semibold))
                }
                ShelfWidget(p: s.player, t: s.timer, sys: s.system, tool: tool, width: 199) { _ in }
                    .allowsHitTesting(false).foregroundStyle(.white).scaleEffect(0.66).frame(
                        width: 132, height: 76
                    )
                    .frame(maxWidth: .infinity).padding(.vertical, 6).background(
                        .black, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            }.padding(8).background(
                .white.opacity(selected ? 0.104 : 0.061),
                in: RoundedRectangle(cornerRadius: 17, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(
                    Color.iris.opacity(selected ? 0.32 : 0.07)))
        }.disabled(!enabled).opacity(enabled || selected ? 1 : 0.52)
            .onDrag {
                dragging = tool
                return NSItemProvider(object: tool.rawValue as NSString)
            }
            .help(selected ? "Remove " + tool.rawValue : "Add " + tool.rawValue)
    }
}

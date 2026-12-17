import AVFoundation
import AppKit
import CoreImage.CIFilterBuiltins
import SwiftUI

struct CalendarView: View {
    @EnvironmentObject var s: Store
    @ObservedObject var sys: SystemInfo
    @LocalState var selected = Date()
    var body: some View {
        VStack(spacing: 12) {
            Header(tool: .calendar)
            DatePicker("", selection: $selected, displayedComponents: .date).datePickerStyle(.graphical)
                .labelsHidden()
            Pill("Open in Calendar", "arrow.up.right") {
                if let u = URL(string: "calshow:\(selected.timeIntervalSinceReferenceDate)") {
                    NSWorkspace.shared.open(u)
                }
            }
            Divider()
            if s.prefs.calendars {
                Cap("Next seven days", .rose)
                if sys.agenda.isEmpty { Text("No upcoming events").foregroundStyle(.secondary) }
                ScrollView {
                    VStack(spacing: 7) {
                        ForEach(sys.agenda) { item in
                            HStack {
                                Capsule().fill(item.color).frame(width: 4, height: 32)
                                Text(item.title).lineLimit(2)
                                Spacer()
                                Text(
                                    item.start.formatted(
                                        date: .abbreviated, time: item.allDay ? .omitted : .shortened)
                                ).foregroundStyle(.secondary).font(.caption)
                            }.padding(9).plate(11)
                        }
                    }
                }
            } else {
                Pill("Connect Calendar", "calendar.badge.plus", tint: .rose) { sys.enableCalendar(s) }
                Spacer()
            }
        }.padding(20)
    }
}
final class MirrorNSView: NSView {
    let capture = AVCaptureSession()
    var preview: AVCaptureVideoPreviewLayer?
    override func layout() {
        super.layout()
        preview?.frame = bounds
    }
}
struct Mirror: NSViewRepresentable {
    func makeNSView(context: Context) -> MirrorNSView {
        let view = MirrorNSView()
        view.wantsLayer = true
        let session = view.capture
        guard let camera = AVCaptureDevice.default(for: .video),
            let input = try? AVCaptureDeviceInput(device: camera), session.canAddInput(input)
        else { return view }
        session.addInput(input)
        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        if let conn = preview.connection, conn.isVideoMirroringSupported {
            conn.automaticallyAdjustsVideoMirroring = false
            conn.isVideoMirrored = true
        }
        view.preview = preview
        view.layer?.addSublayer(preview)
        DispatchQueue.global(qos: .userInitiated).async { session.startRunning() }
        return view
    }
    func updateNSView(_ view: MirrorNSView, context: Context) {}
    static func dismantleNSView(_ view: MirrorNSView, coordinator: ()) { view.capture.stopRunning() }
}
struct Teleprompter: View {
    @EnvironmentObject var s: Store
    @LocalState var offset: Double = 0
    @LocalState var speed: Double = 30
    @LocalState var start: Date?
    @LocalState var tall: CGFloat = 0
    var body: some View {
        VStack(spacing: 12) {
            TimelineView(.animation(minimumInterval: 1 / 60, paused: start == nil)) { c in
                GeometryReader { g in
                    let y = offset + (start.map { c.date.timeIntervalSince($0) * speed } ?? 0)
                    Text(s.note.text.isEmpty ? "Open Notes to write your script." : s.note.text)
                        .font(.system(size: 33, weight: .semibold)).lineSpacing(8).multilineTextAlignment(
                            .center
                        )
                        .frame(width: g.size.width).fixedSize(horizontal: false, vertical: true)
                        .background(
                            GeometryReader { v in
                                Color.clear.onAppear { tall = v.size.height }.onChange(of: v.size.height) {
                                    _, h in tall = h
                                }
                            }
                        )
                        .offset(y: 40 - min(y, max(0, tall - g.size.height + 75)))
                }.clipped()
            }
            HStack {
                Glyph(start == nil ? "play.fill" : "pause.fill", "Scroll") {
                    if let start {
                        offset += Date().timeIntervalSince(start) * speed
                        self.start = nil
                    } else {
                        start = Date()
                    }
                }
                Glyph("backward.end.fill", "Restart") {
                    start = nil
                    offset = 0
                }
                Text("Speed").font(.caption)
                Slider(
                    value: $speed, in: 8...110,
                    onEditingChanged: { on in
                        if on, let start {
                            offset += Date().timeIntervalSince(start) * speed
                            self.start = nil
                        }
                    })
                Pill("Edit note", "pencil") { s.route(.notes) }
            }
        }
    }
}
struct QRPanel: View {
    @EnvironmentObject var s: Store
    @LocalState var text = ""
    var code: NSImage? {
        guard !text.isEmpty, text.utf8.count < 2100 else { return nil }
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(text.utf8)
        guard let ci = f.outputImage?.transformed(by: .init(scaleX: 10, y: 10)),
            let cg = CIContext().createCGImage(ci, from: ci.extent)
        else { return nil }
        return NSImage(cgImage: cg, size: .zero)
    }
    var body: some View {
        VStack(spacing: 14) {
            TextField("Enter a URL or text", text: $text).textFieldStyle(.roundedBorder)
            if let code {
                Image(nsImage: code).resizable().interpolation(.none).scaledToFit().padding(20).background(
                    .white, in: RoundedRectangle(cornerRadius: 12))
                Pill("Copy QR code", "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.writeObjects([code])
                    s.tell("qrcode", "Copied")
                }
            } else {
                Blank(
                    icon: "qrcode", title: text.isEmpty ? "Create a QR code" : "Text too long",
                    subtitle: "Enter text above or scan a region of your screen.")
            }
            Pill("Scan screen", "viewfinder") {
                s.closePanel(.qr)
                s.files.capture(qr: true)
            }
        }
    }
}
struct SnapView: View {
    @EnvironmentObject var s: Store
    var body: some View {
        let targets: [(String, CGRect)] = [
            ("Left", CGRect(x: 0, y: 0, width: 0.5, height: 1)),
            ("Right", CGRect(x: 0.5, y: 0, width: 0.5, height: 1)),
            ("Center", CGRect(x: 0.15, y: 0.1, width: 0.7, height: 0.8)),
            ("Top left", CGRect(x: 0, y: 0, width: 0.5, height: 0.5)),
            ("Top right", CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5)),
            ("Maximize", CGRect(x: 0, y: 0, width: 1, height: 1)),
            ("Bottom left", CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5)),
            ("Bottom right", CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)),
            ("Middle third", CGRect(x: 1 / 3.0, y: 0, width: 1 / 3.0, height: 1)),
        ]
        VStack(spacing: 12) {
            Text(s.system.previousApp?.localizedName ?? "Select a window in another app").foregroundStyle(
                .secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 10) {
                ForEach(targets.indices, id: \.self) { i in
                    let (title, r) = targets[i]
                    Button {
                        s.system.snap(r, store: s)
                    } label: {
                        VStack(spacing: 6) {
                            ZStack(alignment: .topLeading) {
                                RoundedRectangle(cornerRadius: 5).strokeBorder(Color.subtle)
                                RoundedRectangle(cornerRadius: 3).fill(Color.iris).frame(
                                    width: 58 * r.width, height: 38 * r.height
                                ).offset(x: r.minX * 58, y: r.minY * 38)
                            }.frame(width: 58, height: 38)
                            Text(title).font(.caption)
                        }.frame(maxWidth: .infinity).frame(height: 75).plate(12)
                    }
                }
            }
        }
    }
}
struct UtilityView: View {
    @EnvironmentObject var s: Store
    @ObservedObject var sys: SystemInfo
    let tool: Tool
    @LocalState var begin = Date()
    @ViewBuilder var content: some View {
        switch tool {
        case .audio: VolumeView(sys: sys)
        case .stats:
            StatsList(sys: sys).padding(18).plate(14)
            if sys.charge >= 0 {
                Label(
                    "\(sys.charge)% · \(sys.plugged ? "External power":"On battery")",
                    systemImage: "battery.75percent"
                ).foregroundStyle(Color.sea)
            }
            Text(
                "\(ProcessInfo.processInfo.activeProcessorCount) cores · \(ProcessInfo.processInfo.physicalMemory/1_073_741_824) GB memory"
            ).foregroundStyle(.secondary)
        case .qr: QRPanel()
        case .snap: SnapView()
        case .camera: Mirror().clipShape(RoundedRectangle(cornerRadius: 18))
        case .prompt: Teleprompter()
        case .clock:
            TimelineView(.periodic(from: .now, by: 1)) { c in
                VStack(spacing: 5) {
                    Text(c.date.formatted(date: .omitted, time: .standard)).font(
                        .system(size: 45, weight: .semibold, design: .rounded)
                    ).monospacedDigit()
                    Text(c.date.formatted(date: .complete, time: .omitted)).foregroundStyle(.secondary)
                }
            }
        case .breathe:
            TimelineView(.animation(minimumInterval: 1 / 60)) { c in
                let t = max(0, c.date.timeIntervalSince(begin)).truncatingRemainder(dividingBy: 10)
                let value = t < 4 ? t / 4 : (10 - t) / 6
                ZStack {
                    ForEach(0..<6, id: \.self) { i in
                        Circle().fill(
                            LinearGradient(
                                colors: [Color.sea.opacity(0.52), Color.sky.opacity(0.18)],
                                startPoint: .leading, endPoint: .trailing)
                        )
                        .frame(width: 125, height: 125).offset(x: s.reduce ? 30 : 20 + value * 52)
                        .rotationEffect(.degrees(Double(i) * 60 + (s.reduce ? 0 : value * 65)))
                    }
                    Text(t < 4 ? "Inhale" : "Exhale").font(.title3.bold()).shadow(radius: 4)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        default: EmptyView()
        }
    }
    var body: some View {
        VStack(spacing: 17) {
            Header(tool: tool)
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }.padding(20)
    }
}
struct RingView: View {
    @EnvironmentObject var s: Store
    var body: some View {
        let items = Array(s.prefs.tiles.prefix(8))
        ZStack {
            Circle().fill(.black.opacity(0.9)).overlay(Circle().strokeBorder(.white.opacity(0.12)))
            Glyph("xmark", "Close", size: 45, bg: .tracery) { s.closePanel(.ring) }
            ForEach(Array(items.enumerated()), id: \.element) { i, t in
                let a = Double(i) * 2 * Double.pi / Double(items.count)
                Glyph(t.icon, t.rawValue, color: t.tint, size: 54, bg: t.tint.opacity(0.16)) {
                    s.closePanel(.ring)
                    s.route(t)
                }
                .offset(x: sin(a) * 98, y: -cos(a) * 98)
            }
        }.knotchStyle()
    }
}
struct PanelContent: View {
    @EnvironmentObject var s: Store
    var tool: Tool
    var tray: UUID?
    @ViewBuilder var content: some View {
        switch tool {
        case .ribbon: ClipRibbon()
        case .tasks: TaskPanel()
        case .settings: SettingsView()
        case .launcher, .calc: SearchView(tool: tool)
        case .clipboard: HistoryView()
        case .notes: NotesView()
        case .music: MusicView(p: s.player)
        case .focus: TimerView(t: s.timer)
        case .calendar: CalendarView(sys: s.system)
        case .center: CommandView(player: s.player, timer: s.timer, sys: s.system)
        case .floating: TrayPanel(id: tray ?? s.floating)
        default: UtilityView(sys: s.system, tool: tool)
        }
    }
    var body: some View {
        if tool == .desk {
            Desk(player: s.player, timer: s.timer)
        } else if tool == .ring {
            RingView()
        } else if [.center, .floating, .focus, .music, .ribbon, .clipboard, .launcher, .calc, .stats]
            .contains(tool)
        {
            let rounded = RoundedRectangle(cornerRadius: tool == .ribbon ? 25 : 29, style: .continuous)
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    Glass(
                        solid: s.prefs.solidGlass == true
                            || NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
                            || [.music, .focus, .ribbon, .clipboard, .launcher, .calc].contains(tool))
                )
                .clipShape(rounded)
                .overlay(
                    rounded.strokeBorder(Color.white.opacity(0.13), lineWidth: 0.8).allowsHitTesting(false)
                ).knotchStyle()
        } else {
            content.frame(maxWidth: .infinity, maxHeight: .infinity).surface()
        }
    }
}

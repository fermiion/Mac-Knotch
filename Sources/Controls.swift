import AppKit
import SwiftUI

struct CommandView: View {
    @EnvironmentObject var s: Store
    @ObservedObject var player: Player
    @ObservedObject var timer: FocusTimer
    @ObservedObject var sys: SystemInfo
    @LocalState var systemPage = false
    @LocalState var options = false
    @LocalState var hover: Tool?
    @Namespace var selector
    var body: some View {
        VStack(spacing: 8) {
            if systemPage {
                UsageGrid(sys: sys).transition(.opacity.combined(with: .scale(scale: 0.97)))
            } else {
                VStack(spacing: 8) {
                    MediaStrip(p: player, width: 293).frame(maxWidth: .infinity).frame(height: 141)
                        .background(
                            Color(white: 0.09), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    ScrollView(showsIndicators: false) {
                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8
                        ) {
                            ForEach(s.prefs.tiles) { tool in
                                let live =
                                    (tool == .awake && s.awake) || (tool == .focus && timer.running)
                                    || (tool == .memo && s.recording) || (tool == .record && s.screencasting)
                                Button {
                                    s.route(tool)
                                } label: {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 20, style: .continuous).fill(
                                            .white.opacity(hover == tool ? 0.14 : 0.055))
                                        Image(systemName: tool.icon).font(
                                            .system(size: 15, weight: .semibold)
                                        )
                                        .foregroundStyle(live ? .black : .white.opacity(0.75))
                                        .frame(width: 34, height: 34).background(
                                            live ? Color.apricot : .clear, in: Circle())
                                        if live && tool == .focus {
                                            Text(stamp(Double(timer.left))).font(
                                                .system(size: 9, weight: .semibold)
                                            ).offset(y: 25)
                                        }
                                    }.frame(height: 73)
                                }.onHover { hover = $0 ? tool : nil }
                                    .help(tool.rawValue).accessibilityLabel(tool.rawValue)
                            }
                        }
                    }
                }.transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
            HStack {
                Glyph("ellipsis", "More actions", size: 36, bg: .white.opacity(0.14)) { options.toggle() }
                    .popover(isPresented: $options, arrowEdge: .bottom) {
                        VStack(alignment: .leading, spacing: 14) {
                            Button("Launcher") {
                                options = false
                                s.route(.launcher)
                            }
                            Button("Audio output") {
                                options = false
                                s.route(.audio)
                            }
                            Button("Close Command Center") {
                                options = false
                                s.closePanel(.center)
                            }
                            Divider()
                            Button("Quit Mac Knotch") { NSApp.terminate(nil) }
                        }.buttonStyle(Press()).padding(16).frame(width: 205)
                    }
                Spacer()
                HStack(spacing: 1) {
                    pageButton(false, "square.grid.2x2.fill")
                    pageButton(true, "cpu.fill")
                }.padding(3).background(.white.opacity(0.11), in: Capsule())
                Spacer()
                Glyph("slider.horizontal.3", "Settings", size: 36, bg: .white.opacity(0.14)) {
                    s.route(.settings)
                }
            }.frame(height: 37)
        }.padding(9).animation(s.quick, value: systemPage)
    }
    func pageButton(_ system: Bool, _ icon: String) -> some View {
        Button {
            systemPage = system
            s.sizeCommandCenter(system)
        } label: {
            Image(systemName: icon).font(.system(size: 14, weight: .semibold)).frame(width: 38, height: 28)
                .foregroundStyle(.white.opacity(systemPage == system ? 1 : 0.65))
                .background {
                    if systemPage == system {
                        Capsule().fill(.white.opacity(0.17)).matchedGeometryEffect(
                            id: "section", in: selector)
                    }
                }
        }.help(system ? "System Stats" : "Controls")
    }
}
struct MiniGraph: View {
    let values: [Double]
    var tint: Color = .white
    var body: some View {
        Canvas { context, sz in
            guard let last = values.last else { return }
            let start = CGPoint(x: sz.width, y: sz.height * (1 - last))
            var line = Path()
            line.move(to: start)
            for (i, v) in values.suffix(48).reversed().enumerated() {
                line.addLine(to: CGPoint(x: sz.width - Double(i) * sz.width / 47, y: sz.height * (1 - v)))
            }
            if values.count == 1 { line.addLine(to: CGPoint(x: sz.width - 6, y: start.y)) }
            context.stroke(
                line, with: .color(tint), style: .init(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            line.addLine(to: CGPoint(x: line.currentPoint?.x ?? 0, y: sz.height))
            line.addLine(to: CGPoint(x: sz.width, y: sz.height))
            line.closeSubpath()
            context.fill(
                line,
                with: .linearGradient(
                    .init(colors: [tint.opacity(0.23), tint.opacity(0.035)]), startPoint: .zero,
                    endPoint: .init(x: 0, y: sz.height)))
        }
    }
}
struct UsageGrid: View {
    @ObservedObject var sys: SystemInfo
    var total: Double { Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824 }
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                metric(
                    "CPU", "cpu.fill", sys.cpu, "\(ProcessInfo.processInfo.activeProcessorCount) cores",
                    sys.cpuHistory, "User \(Int((max(0,sys.cpu-sys.kernelLoad)*100).rounded()))%",
                    "Sys \(Int((sys.kernelLoad*100).rounded()))%")
                metric(
                    "Memory", "memorychip.fill", sys.ram, "\(Int(total)) GB", sys.ramHistory,
                    String(format: "%.2f GB", sys.ram * total), "of \(Int(total)) GB")
            }
            HStack(spacing: 8) {
                network
                bar("Disk", "internaldrive.fill", sys.disk, .red)
            }.frame(height: 76)
        }.monospacedDigit().modifier(MetricsSubscription(system: sys))
    }
    var network: some View {
        HStack(spacing: 3) {
            VStack(alignment: .leading, spacing: 3) {
                Label("Network", systemImage: "arrow.up.arrow.down").font(
                    .system(size: 12, weight: .semibold))
                Text(NetworkMeter.rate(sys.traffic.download)).font(
                    .system(size: 17, weight: .semibold, design: .rounded))
                Text(NetworkMeter.rate(sys.traffic.upload) + " up").font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
            }.lineLimit(1).minimumScaleFactor(0.8).fixedSize(horizontal: true, vertical: false)
            MiniGraph(values: sys.traffic.series).frame(maxWidth: .infinity)
        }.padding(10).frame(maxWidth: .infinity, maxHeight: .infinity).plate(19)
    }
    func bar(_ title: String, _ symbol: String, _ value: Double, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(title, systemImage: symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(c)
            Text("\(Int((value*100).rounded()))%").font(
                .system(size: 21, weight: .semibold, design: .rounded))
            Meter(value: value, tint: c)
        }.padding(11).frame(maxWidth: .infinity, maxHeight: .infinity).plate(19)
    }
    func metric(
        _ title: String, _ icon: String, _ value: Double, _ hint: String, _ values: [Double],
        _ leading: String, _ trailing: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(title, systemImage: icon)
                Spacer()
                Text(hint).font(.caption).foregroundStyle(.secondary)
            }.lineLimit(1).minimumScaleFactor(0.7)
            Text("\(Int((value*100).rounded()))%").font(
                .system(size: 28, weight: .semibold, design: .rounded))
            MiniGraph(values: values.isEmpty ? [value] : values)
            HStack {
                Text(leading)
                Spacer()
                Text(trailing).foregroundStyle(.secondary)
            }.font(.system(size: 10.5, weight: .semibold)).padding(7).plate(9)
        }.padding(10).frame(maxWidth: .infinity, maxHeight: .infinity).background(
            .white.opacity(0.05), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
struct MusicView: View {
    @EnvironmentObject var s: Store
    @ObservedObject var p: Player
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .top) {
                Color(white: 0.055)
                if let art = p.cover {
                    Image(nsImage: art).resizable().scaledToFill().frame(
                        width: g.size.width, height: g.size.height
                    ).clipped().blur(radius: 35)
                    Image(nsImage: art).resizable().scaledToFill().frame(
                        width: g.size.width, height: g.size.width
                    ).clipped()
                        .mask(
                            LinearGradient(
                                stops: [
                                    .init(color: .white, location: 0.4), .init(color: .clear, location: 1),
                                ], startPoint: .top, endPoint: .bottom))
                } else {
                    RadialGradient(
                        colors: [Color.white.opacity(0.085), .clear], center: .topLeading, startRadius: 0,
                        endRadius: 400)
                    ArtworkPlaceholder().offset(y: 74)
                }
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.15),
                        .init(color: .black.opacity(0.45), location: 0.48),
                        .init(color: .black.opacity(0.75), location: 1),
                    ], startPoint: .top, endPoint: .bottom)
                VStack(spacing: 12) {
                    HStack {
                        Glyph("xmark", "Close", size: 28, bg: .black.opacity(0.35)) { s.closePanel(.music) }
                        Spacer()
                        Glyph(
                            "arrow.up.left.and.arrow.down.right", "Desk clock", size: 28,
                            bg: .black.opacity(0.35)
                        ) { s.route(.desk) }
                    }
                    Spacer()
                    if p.showQueue {
                        queue.transition(.move(edge: .bottom).combined(with: .opacity))
                    } else if !p.currentLine.isEmpty {
                        Text(p.currentLine).font(.title3.bold()).lineLimit(2).multilineTextAlignment(.center)
                            .shadow(radius: 4).frame(maxWidth: .infinity).transition(.opacity)
                    }
                    HStack(spacing: 9) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(p.title).font(.system(size: 20, weight: .bold)).lineLimit(1)
                            Text(p.artist).font(.system(size: 15, weight: .medium)).foregroundStyle(
                                .white.opacity(0.7)
                            ).lineLimit(1)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        Glyph("plus", "Add audio", size: 30, bg: .white.opacity(0.15)) { p.choose() }
                        Glyph(
                            "list.bullet", "Playing next", color: p.showQueue ? .black : .white, size: 30,
                            bg: p.showQueue ? .white : .white.opacity(0.15)
                        ) { p.showQueue.toggle() }
                    }
                    Scrubber(player: p, large: true, tint: .white.opacity(0.87))
                    HStack {
                        if p.source == "Local" {
                            Glyph("shuffle", "Shuffle", color: p.shuffled ? .white : .white.opacity(0.46)) {
                                p.shuffled.toggle()
                            }
                        }
                        Spacer()
                        Glyph("backward.fill", "Previous", size: 48) { p.skip(-1) }
                        Spacer()
                        Glyph(p.active ? "pause.fill" : "play.fill", "Play or pause", size: 61) { p.toggle() }
                        Spacer()
                        Glyph("forward.fill", "Next", size: 48) { p.skip(1) }
                        Spacer()
                        if p.source == "Local" {
                            Glyph("repeat.1", "Repeat", color: p.looping ? .white : .white.opacity(0.46)) {
                                p.looping.toggle()
                            }
                        }
                    }
                    VolumeView(sys: s.system).tint(.white).frame(height: 24)
                    if s.prefs.externalMedia || s.prefs.automaticMedia != false {
                        Picker("", selection: Binding(get: { p.source }, set: { p.select($0) })) {
                            ForEach(
                                (s.prefs.automaticMedia == false ? [] : ["Auto"]) + ["Local"]
                                    + (s.prefs.externalMedia ? ["Music", "Spotify"] : []), id: \.self
                            ) { Text($0).tag($0) }
                        }.pickerStyle(.segmented).labelsHidden()
                    }
                }.padding(19)
            }.frame(width: g.size.width, height: g.size.height).clipped().animation(
                s.quick, value: p.showQueue)
        }
    }
    var queue: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Playing Next").font(.headline)
            if p.tracks.isEmpty {
                Text("Add audio files to start a queue.").foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(p.tracks.indices, id: \.self) { i in
                            Button {
                                p.play(i)
                            } label: {
                                HStack {
                                    Image(systemName: p.index == i ? "waveform" : "music.note")
                                    Text(p.tracks[i].lastPathComponent).lineLimit(1)
                                    Spacer()
                                }
                                .padding(8).background(
                                    .white.opacity(p.index == i ? 0.18 : 0.04),
                                    in: RoundedRectangle(cornerRadius: 9))
                            }
                        }
                    }
                }.frame(maxHeight: 103)
            }
        }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(
            .black.opacity(0.64), in: RoundedRectangle(cornerRadius: 16))
    }
}
struct ArtworkPlaceholder: View {
    @EnvironmentObject var s: Store
    var body: some View {
        Button {
            s.player.choose()
        } label: {
            Art(tool: .music, size: 130)
        }.help("Choose a track")
    }
}
struct TimerView: View {
    @EnvironmentObject var s: Store
    @ObservedObject var t: FocusTimer
    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Text("Pomodoro · \(t.completed) sessions").font(.system(size: 12, weight: .medium))
                    .foregroundStyle(
                        .secondary)
                Spacer()
                Glyph("plus", "Add one minute", size: 26, bg: .tracery) {
                    t.left += 60
                    t.length += 60
                    if let end = t.end { t.end = end.addingTimeInterval(60) }
                }
                Glyph("gearshape", "Settings", size: 26, bg: .tracery) { s.route(.settings) }
                Glyph("xmark", "Close", size: 26, bg: .tracery) { s.closePanel(.focus) }
            }
            FocusStrip(t: t, width: 307)
        }.padding(19)
    }
}

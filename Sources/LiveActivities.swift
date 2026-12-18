import SwiftUI

enum ActivityKind: String, Identifiable {
    case test, notice, song, timer, voice, screen, power, transfer, quiet
    var id: Self { self }
    var label: String {
        switch self {
        case .test: "Notch test"
        case .notice: "Alert"
        case .song: "Now Playing"
        case .timer: "Focus timer"
        case .voice: "Voice memo"
        case .screen: "Screen recording"
        case .power: "Charging"
        case .transfer: "File activity"
        case .quiet: "Open shelf"
        }
    }
}

/// A symmetric central region reserves the camera cutout. Extra activities sit
/// outside it. Hit testing and drawing use the same dimensions on each screen.
struct ActivityLayout: Equatable {
    var primary: ActivityKind
    var extras: [ActivityKind]
    var width: CGFloat
    var detailed: Bool
    var showingVolume: Bool
    var extraWidth: CGFloat { CGFloat(extras.count) * 86 }
    @MainActor init(_ s: Store, model: IslandState) {
        // The volume display owns both sides of the cutout, including hit testing.
        showingVolume = s.volumeNotice != nil
        if showingVolume {
            primary = .notice
            detailed = false
            width = min(model.width, model.safeWidth + 108)
            extras = []
            return
        }
        var active = [ActivityKind]()
        if s.trialUntil != nil { active.append(.test) }
        if s.notice != nil { active.append(.notice) }
        if s.player.visible { active.append(.song) }
        if s.screencasting { active.append(.screen) }
        if s.recording { active.append(.voice) }
        if s.timer.running { active.append(.timer) }
        if s.busy > 0 { active.append(.transfer) }
        if s.prefs.showPowerActivity == true && s.system.plugged && s.system.charge >= 0 {
            active.append(.power)
        }
        primary = active.first ?? .quiet
        detailed = primary == .song && s.player.banner && s.prefs.showSongBanner != false
        let add: CGFloat
        switch primary {
        case .notice: add = 270
        case .test: add = 266
        case .song: add = detailed ? 300 : 88
        case .timer, .voice, .screen: add = 132
        case .power, .transfer: add = 114
        case .quiet:
            width = 0
            extras = []
            return
        }
        width = min(model.width, model.safeWidth + add + (model.over ? 4 : 0))
        let capacity = max(0, Int((model.width - width + 32) / 172))
        extras = Array(active.dropFirst().prefix(capacity))
    }
}

struct ActivityStrip: View {
    @EnvironmentObject var s: Store
    @ObservedObject var p: Player
    @ObservedObject var timer: FocusTimer
    @ObservedObject var sys: SystemInfo
    let layout: ActivityLayout
    let safe: CGFloat
    var notice: Notice? { layout.showingVolume ? s.volumeNotice : s.notice }
    var stampText: String { stamp(Double(timer.left)) }
    var body: some View {
        HStack(spacing: 0) {
            left.frame(maxWidth: .infinity)
            Color.clear.frame(width: safe)
            right.frame(maxWidth: .infinity)
        }.padding(.horizontal, 10).lineLimit(1).contentShape(Rectangle())
            .animation(s.quick, value: layout.primary).animation(s.quick, value: layout.detailed)
            .accessibilityElement(children: .combine).accessibilityLabel(layout.primary == .notice ? notice?.text ?? "Alert" : layout.primary.label)
    }
    @ViewBuilder var left: some View {
        switch layout.primary {
        case .test:
            HStack(spacing: 5) {
                Emblem(side: 21)
                Text("Mac Knotch").font(.system(size: 12, weight: .bold))
            }
        case .notice:
            Image(systemName: notice?.icon ?? "checkmark")
                .font(.system(size: layout.showingVolume ? 13 : 15, weight: .medium))
                .contentTransition(s.reduce ? .identity : .symbolEffect(.replace))
        case .song:
            HStack(spacing: 8) {
                Album(player: p, size: 22).id(p.title).transition(
                    .opacity.combined(with: .scale(scale: 0.84)))
                if layout.detailed {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(p.title).font(.system(size: 11.5, weight: .bold))
                        Text(p.artist).font(.system(size: 10)).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        case .quiet: Color.clear
        default: ActivitySymbol(kind: layout.primary)
        }
    }
    @ViewBuilder var right: some View {
        switch layout.primary {
        case .test:
            Label("Notch test", systemImage: "checkmark.circle.fill").foregroundStyle(Color.sea).font(
                .system(size: 12, weight: .bold))
        case .notice:
            if let level = notice?.level {
                Meter(value: level, tint: .white.opacity(0.94), height: 4)
                    .frame(width: 40)
                    .animation(s.reduce ? nil : .easeOut(duration: 0.13), value: level)
            } else {
                Text(notice?.text ?? "").font(.caption.bold()).minimumScaleFactor(0.82)
            }
        case .song:
            HStack(spacing: 9) {
                if layout.detailed {
                    ProgressReader(clock: p.clock) { seconds in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(
                                p.duration > 0 ? "\(stamp(seconds))  /  \(stamp(p.duration))" : p.application
                            )
                            .font(.system(size: 10.5, weight: .medium, design: .rounded)).monospacedDigit()
                            if p.duration > 0 { Meter(value: seconds / p.duration, tint: .white, height: 3) }
                        }.frame(width: 93)
                    }
                }
                if p.active {
                    Wave(playing: true)
                } else {
                    Image(systemName: "pause.fill").foregroundStyle(.secondary).font(.caption)
                }
            }
        case .quiet: Color.clear
        default: ActivityNumber(kind: layout.primary, timer: timer, sys: sys)
        }
    }
}
struct ActivitySymbol: View {
    let kind: ActivityKind
    var body: some View {
        Group {
            switch kind {
            case .voice: Image(systemName: "mic.fill").foregroundStyle(Color.rose)
            case .screen: Image(systemName: "record.circle").foregroundStyle(Color.red)
            case .timer: Image(systemName: "timer").foregroundStyle(Color.orange)
            case .power: Image(systemName: "battery.100percent.bolt").foregroundStyle(Color.sea)
            case .transfer: Image(systemName: "arrow.down.circle.fill").foregroundStyle(Color.sky)
            default: EmptyView()
            }
        }.font(.system(size: 14, weight: .semibold))
    }
}
struct ActivityNumber: View {
    @EnvironmentObject var s: Store
    let kind: ActivityKind
    @ObservedObject var timer: FocusTimer
    @ObservedObject var sys: SystemInfo
    var body: some View {
        Group {
            switch kind {
            case .timer: Text(stamp(Double(timer.left))).foregroundStyle(Color.orange)
            case .voice, .screen:
                let start = kind == .voice ? s.voiceStart : s.screenStart
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    Text(stamp(ctx.date.timeIntervalSince(start ?? ctx.date))).foregroundStyle(Color.rose)
                }
            case .power: Text("\(sys.charge)%").foregroundStyle(Color.sea)
            case .transfer: Text("\(s.busy)").foregroundStyle(Color.sky)
            default: EmptyView()
            }
        }.font(.system(size: 11.5, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1)
            .minimumScaleFactor(0.70)
    }
}
extension IslandView {
    var activity: ActivityLayout { ActivityLayout(s, model: model) }
    var companions: some View {
        HStack(spacing: 6) {
            ForEach(activity.extras) { item in
                Button {
                    switch item {
                    case .song: s.route(.music)
                    case .voice: s.route(.memo)
                    case .screen: s.route(.record)
                    case .timer: s.route(.focus)
                    case .power: s.route(.stats)
                    default: model.select(.tray)
                    }
                } label: {
                    HStack(spacing: 5) {
                        if item == .song {
                            Album(player: p, size: 20)
                            Wave(playing: p.active)
                        } else {
                            ActivitySymbol(kind: item)
                            ActivityNumber(kind: item, timer: timer, sys: sys)
                        }
                    }.frame(width: 80, height: min(30, model.bar)).background(Color.black, in: Capsule())
                        .overlay(Capsule().strokeBorder(.white.opacity(0.14)))
                }.help((item == .voice || item == .screen ? "Stop " : "") + item.label)
                    .transition(.opacity.combined(with: .scale(scale: 0.82, anchor: .leading)))
            }
        }
    }
}

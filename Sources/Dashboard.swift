import AppKit
import SwiftUI

struct PlaybackSettings: View {
    @EnvironmentObject var s: Store
    @ObservedObject var player: Player
    var compact = false
    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 7 : 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Follow Mac playback").font(.system(size: 13, weight: .semibold))
                    Text(player.connection).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer()
                if s.prefs.automaticMedia != false {
                    Button {
                        player.select("Auto")
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.clockwise")
                            Text(player.source == "Auto" ? "Reconnect" : "Use Auto")
                        }
                        .padding(.horizontal, 10).frame(height: 26).background(
                            .white.opacity(0.1), in: Capsule())
                    }.font(.caption.bold()).help("Reconnect to the Mac Now Playing service")
                }
                Toggle(
                    "",
                    isOn: Binding(
                        get: { s.prefs.automaticMedia != false },
                        set: { enabled in
                            s.prefs.automaticMedia = enabled
                            player.setAutomatic(enabled)
                        })
                ).labelsHidden().accessibilityLabel("Follow Mac playback")
            }
            Divider()
            HStack {
                Text("Show track details when a song starts")
                Spacer()
                Toggle(
                    "",
                    isOn: Binding(
                        get: { s.prefs.showSongBanner != false }, set: { s.prefs.showSongBanner = $0 })
                ).labelsHidden().accessibilityLabel("Show track details")
            }
            HStack {
                Text("Show battery while plugged in")
                Spacer()
                Toggle(
                    "",
                    isOn: Binding(
                        get: { s.prefs.showPowerActivity == true }, set: { s.prefs.showPowerActivity = $0 })
                ).labelsHidden().accessibilityLabel("Show battery while plugged in")
            }
        }.padding(.horizontal, 15).padding(.vertical, compact ? 9 : 15).plate(18)
    }
}

struct ActivityOverview: View {
    @EnvironmentObject var s: Store
    @ObservedObject var player: Player
    @ObservedObject var timer: FocusTimer
    @ObservedObject var sys: SystemInfo
    var compact = false
    @LocalState private var model = IslandState()
    var active: Bool {
        player.visible || timer.running || s.recording || s.screencasting || s.trialUntil != nil || s.busy > 0
            || s.notice != nil || s.volumeNotice != nil
    }
    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 9 : 16) {
            ZStack(alignment: .top) {
                let layout = ActivityLayout(s, model: model)
                KnotchBackdrop(idle: layout.primary == .quiet)
                if layout.primary != .quiet {
                    ActivityStrip(p: player, timer: timer, sys: sys, layout: layout, safe: model.safeWidth)
                        .frame(width: layout.width, height: 34)
                        .background(.black, in: IslandShape(pill: false)).clipShape(IslandShape(pill: false))
                        .scaleEffect(0.83, anchor: .top).animation(s.spring, value: layout)
                }
                VStack(spacing: compact ? 4 : 9) {
                    Text(
                        s.trialUntil != nil
                            ? "Look at the top of your screen"
                            : active
                                ? "Activity in progress"
                                : player.source == "Auto" ? "Your music, up top" : player.application
                    )
                    .font(.system(size: compact ? 17 : 20, weight: .bold))
                    Text(detail).font(.system(size: 12, weight: .medium)).foregroundStyle(
                        .white.opacity(0.88)
                    )
                    .lineLimit(2).multilineTextAlignment(.center)
                }.shadow(color: .black.opacity(0.44), radius: 5, y: 1).padding(.top, compact ? 39 : 56)
                    .padding(
                        .horizontal, 24
                    ).frame(maxWidth: 320)
            }.frame(height: compact ? 102 : 138).clipShape(
                RoundedRectangle(cornerRadius: 22, style: .continuous))
            HStack(spacing: 11) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        Album(player: player, size: 44)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(player.title).font(.system(size: 14, weight: .bold))
                            Text(player.sample == nil && !player.active ? "Now Playing" : player.artist)
                                .foregroundStyle(.secondary).font(.caption)
                        }.lineLimit(1)
                        Spacer(minLength: 0)
                        if player.active { Wave(playing: true) }
                    }
                    ProgressReader(clock: player.clock) { seconds in
                        Meter(
                            value: player.duration > 0 ? seconds / player.duration : 0,
                            tint: Color.apricot,
                            height: 4)
                    }
                    HStack(spacing: 5) {
                        Glyph("backward.fill", "Previous", size: 28) { player.skip(-1) }
                        Glyph(
                            player.active ? "pause.fill" : "play.fill", "Play or pause", size: 30,
                            bg: .tracery
                        ) { player.toggle() }
                        Glyph("forward.fill", "Next", size: 28) { player.skip(1) }
                        Spacer()
                        Glyph("plus", "Add audio", size: 26) { player.choose() }
                        Glyph("arrow.up.left.and.arrow.down.right", "Open player", size: 26, bg: .tracery) {
                            s.route(.music)
                        }
                    }
                }.padding(14).frame(maxWidth: .infinity).frame(height: 136).plate(18)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Image(systemName: "timer").foregroundStyle(Color.apricot)
                        Text(timer.resting ? "Break" : "Focus").fontWeight(.semibold).help("Pomodoro")
                            .accessibilityLabel(timer.resting ? "Pomodoro break" : "Pomodoro focus")
                        Spacer()
                        Glyph("arrow.up.left.and.arrow.down.right", "Open Pomodoro", size: 24, bg: .tracery) {
                            s.route(.focus)
                        }
                    }
                    Text(stamp(Double(timer.left))).font(.system(size: 30, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    HStack(spacing: 7) {
                        Pill(
                            timer.running ? "Pause" : "Start", timer.running ? "pause.fill" : "play.fill",
                            tint: .apricot
                        ) { timer.toggle() }
                        Glyph(
                            "arrow.counterclockwise", "Reset timer", color: .subtle, size: 28, bg: .tracery
                        ) { timer.resetCurrent(s.prefs) }
                    }
                }.padding(14).frame(width: 166, height: 136).plate(18)
            }
            HStack(spacing: 8) {
                ForEach([Tool.files, .clipboard, .launcher, .notes, .center]) { tool in
                    Button {
                        s.route(tool)
                    } label: {
                        VStack(spacing: 7) {
                            Image(systemName: tool.icon).font(.system(size: 17, weight: .medium)).frame(
                                height: 21)
                            Text(tool == .center ? "Controls" : tool.rawValue).font(.caption).lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }.frame(maxWidth: .infinity).frame(height: 52).contentShape(Rectangle())
                    }
                }
            }.padding(.vertical, 3)
                .background(
                    GlassSurface(
                        shape: RoundedRectangle(cornerRadius: 20, style: .continuous),
                        solid: s.prefs.solidGlass == true))
            PlaybackSettings(player: player, compact: compact)
        }
    }
    var detail: String {
        if s.trialUntil != nil { return "A test badge will appear for six seconds." }
        if s.screencasting || s.recording { return "Recording is active. Click the red indicator to stop." }
        if player.visible { return player.application + "  ·  " + player.title }
        if timer.running { return "Your countdown is visible in the notch." }
        if s.busy > 0 { return "Working on your tray files." }
        if let notice = s.volumeNotice ?? s.notice { return notice.text }
        if player.source == "Local" {
            return "Add a local audio file or switch to Auto to follow other apps."
        }
        if player.manual { return player.connection }
        return "Play a song to see controls in the notch."
    }
}

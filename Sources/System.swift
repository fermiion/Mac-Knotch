import AVFoundation
import AppKit
import ApplicationServices
import CoreAudio
import EventKit
import IOKit.ps
import SwiftUI

extension Color {
    static let iris = Color(red: 0.78, green: 0.78, blue: 0.85)
    static let rose = Color(red: 0.94, green: 0.59, blue: 0.56)
    static let apricot = Color(red: 0.98, green: 0.68, blue: 0.41)
    static let lemon = Color(red: 0.89, green: 0.79, blue: 0.55)
    static let sea = Color(red: 0.60, green: 0.79, blue: 0.72)
    static let sky = Color(red: 0.63, green: 0.76, blue: 0.88)
    static let ink = Color(white: 0.095)
    static let subtle = Color.white.opacity(0.56)
    static let tracery = Color.white.opacity(0.095)
    static let accents: [Color] = [.sky, .iris, .sea, .rose, .apricot]
}
func stamp(_ seconds: Double) -> String {
    let t = Int(max(0, seconds.isFinite ? seconds : 0))
    return String(format: "%02d:%02d", t / 60, t % 60)
}
@MainActor final class FocusTimer: ObservableObject {
    @Published var end: Date?
    @Published var left = 1500
    @Published var length = 1500
    @Published var resting = false
    @Published var chime = true
    @Published var completed = 0
    var token: Timer?
    var done: () -> Void = {}
    var running: Bool { end != nil }
    func resetCurrent(_ prefs: Preferences) {
        reset(resting ? prefs.breakMinutes : prefs.focusMinutes, rest: resting)
    }
    func reset(_ minutes: Int, rest: Bool = false) {
        token?.invalidate()
        end = nil
        resting = rest
        length = max(1, minutes) * 60
        left = length
    }
    func toggle() {
        if running {
            tick()
            token?.invalidate()
            end = nil
            return
        }
        if left <= 0 { left = length }
        end = Date().addingTimeInterval(Double(left))
        let timer = Timer(fire: Date().addingTimeInterval(1), interval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 0.035
        RunLoop.main.add(timer, forMode: .common)
        token = timer
    }
    func tick(now: Date = Date()) {
        guard let end else { return }
        let seconds = max(0, Int(ceil(end.timeIntervalSince(now))))
        if left != seconds { left = seconds }
        if seconds == 0 {
            token?.invalidate()
            self.end = nil
            if !resting { completed += 1 }
            done()
        }
    }
}
enum Output {
    static func device() -> AudioDeviceID {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &id)
        return id
    }
    static func address(_ key: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: key, mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain
        )
    }
    static func read() -> (Double, Bool)? {
        let id = device()
        var a = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        var size: UInt32 = 4
        var volume: Float32 = 0
        guard id != 0, AudioObjectGetPropertyData(id, &a, 0, nil, &size, &volume) == noErr else { return nil }
        var mute: UInt32 = 0
        a = address(kAudioDevicePropertyMute)
        AudioObjectGetPropertyData(id, &a, 0, nil, &size, &mute)
        return (Double(volume), mute == 1)
    }
    static func set(_ value: Double) {
        var a = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        var volume = Float32(min(1, max(value, 0)))
        AudioObjectSetPropertyData(device(), &a, 0, nil, 4, &volume)
    }
    static func mute(_ on: Bool) {
        var a = address(kAudioDevicePropertyMute)
        var value: UInt32 = on ? 1 : 0
        AudioObjectSetPropertyData(device(), &a, 0, nil, 4, &value)
    }
}
struct AgendaItem: Identifiable {
    let id = UUID()
    let title: String
    let start: Date
    let allDay: Bool
    let color: Color
}
struct MetricsSubscription: ViewModifier {
    let system: SystemInfo
    @LocalState private var id = UUID()
    func body(content: Content) -> some View {
        content.onAppear { system.beginMetrics(id) }.onDisappear { system.endMetrics(id) }
    }
}
@MainActor final class SystemInfo: ObservableObject {
    @Published var charge = -1
    @Published var plugged = false
    @Published var cpu: Double = 0
    @Published var ram: Double = 0
    @Published var disk: Double = 0
    @Published var volume: Double = -1
    @Published var muted = false
    @Published var agenda: [AgendaItem] = []
    let events = EKEventStore()
    var previous: (UInt64, UInt64, UInt64)?
    var kernelLoad = 0.0
    var traffic = NetworkMeter()
    var cpuHistory: [Double] = []
    var ramHistory: [Double] = []
    var activity: NSObjectProtocol?
    var monitor: Timer?
    var counter = 0
    var recorder: AVAudioRecorder?
    var previousCharge: Int?
    var previousPlug = false
    var lastCaps = false
    var previousApp: NSRunningApplication?
    private var metricsReaders = Set<UUID>()
    func beginMetrics(_ id: UUID) {
        if metricsReaders.insert(id).inserted && metricsReaders.count == 1 {
            previous = nil
            sampleMetrics()
        }
    }
    func endMetrics(_ id: UUID) {
        metricsReaders.remove(id)
    }
    func start(_ store: Store) {
        monitor?.invalidate()
        info()
        lastCaps = NSEvent.modifierFlags.contains(.capsLock)
        if store.prefs.calendars { refreshEvents() }
        monitor = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: true) { [weak self, weak store] _ in
            MainActor.assumeIsolated {
                guard let self, let store else { return }
                self.counter += 1
                if self.counter % 9 == 0 {
                    self.info()
                    if self.charge >= 0, let old = self.previousCharge, store.prefs.hud {
                        if self.previousPlug != self.plugged {
                            store.tell(
                                self.plugged ? "bolt.fill" : "battery.50percent",
                                self.plugged ? "Charging \(self.charge)%" : "Battery \(self.charge)%")
                        } else if old > self.charge && [20, 10, 5].contains(self.charge) {
                            store.tell("battery.25percent", "Low battery \(self.charge)%")
                        }
                    }
                    self.previousCharge = self.charge
                    self.previousPlug = self.plugged
                }
                let caps = NSEvent.modifierFlags.contains(.capsLock)
                if caps != self.lastCaps {
                    self.lastCaps = caps
                    if store.prefs.hud {
                        store.tell("capslock.fill", caps ? "Caps Lock on" : "Caps Lock off")
                    }
                }
                if self.counter % 180 == 0 && store.prefs.calendars { self.refreshEvents() }
                if let (v, m) = Output.read() {
                    if abs(self.volume - v) > 0.001 || self.muted != m {
                        if self.volume >= 0 && store.prefs.hud {
                            store.tell(
                                m || v < 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill",
                                m ? "Muted" : "\(Int((v*100).rounded()))%", m ? 0 : v)
                        }
                        self.volume = v
                        self.muted = m
                    }
                } else if self.volume != -1 {
                    self.volume = -1
                }
            }
        }
        monitor?.tolerance = 0.06
    }
    func info() {
        if let list = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let sources = IOPSCopyPowerSourcesList(list)?.takeRetainedValue() as? [CFTypeRef]
        {
            for source in sources {
                guard
                    let desc = IOPSGetPowerSourceDescription(list, source)?.takeUnretainedValue()
                        as? [String: Any], let pct = desc[kIOPSCurrentCapacityKey] as? Int
                else { continue }
                let connected = desc[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
                if charge != pct { charge = pct }
                if plugged != connected { plugged = connected }
                break
            }
        }
        if !metricsReaders.isEmpty { sampleMetrics() }
    }
    private func sampleMetrics() {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var ticks = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: ticks) / 4)
        let status = withUnsafeMutablePointer(to: &ticks) { p in
            p.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        if status == KERN_SUCCESS {
            let (a, b, c, d) = ticks.cpu_ticks
            let total = UInt64(a) + UInt64(b) + UInt64(c) + UInt64(d)
            let idle = UInt64(c)
            if let (t, i, b0) = previous, total > t, idle >= i, UInt64(b) >= b0 {
                kernelLoad = Double(UInt64(b) - b0) / Double(total - t)
                cpu = min(1, max(0, 1 - Double(idle - i) / Double(total - t)))
            }
            previous = (total, idle, UInt64(b))
        }
        var vm = vm_statistics64()
        count = mach_msg_type_number_t(MemoryLayout.size(ofValue: vm) / 4)
        let ok = withUnsafeMutablePointer(to: &vm) { p in
            p.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        if ok == KERN_SUCCESS {
            ram = min(
                1,
                Double(vm.active_count + vm.wire_count + vm.compressor_page_count)
                    * Double(vm_kernel_page_size) / Double(ProcessInfo.processInfo.physicalMemory))
        }
        traffic.refresh()
        cpuHistory.append(cpu)
        ramHistory.append(ram)
        if cpuHistory.count > 48 { cpuHistory.removeFirst(cpuHistory.count - 48) }
        if ramHistory.count > 48 { ramHistory.removeFirst(ramHistory.count - 48) }
        if let stats = try? FileManager.default.attributesOfFileSystem(forPath: "/"),
            let total = stats[.systemSize] as? NSNumber, let free = stats[.systemFreeSize] as? NSNumber
        {
            disk = 1 - free.doubleValue / max(total.doubleValue, 1)
        }
    }
    func toggleAwake(_ store: Store) {
        if let activity {
            ProcessInfo.processInfo.endActivity(activity)
            self.activity = nil
        } else {
            activity = ProcessInfo.processInfo.beginActivity(
                options: [.idleDisplaySleepDisabled, .idleSystemSleepDisabled],
                reason: "Mac Knotch Stay Awake")
        }
        store.awake = activity != nil
        store.tell("cup.and.saucer.fill", store.awake ? "Staying awake" : "Sleep restored")
    }
    func enableCalendar(_ store: Store) {
        Task {
            do {
                let ok = try await events.requestFullAccessToEvents()
                store.prefs.calendars = ok
                if ok {
                    refreshEvents()
                } else {
                    store.showProblem("Allow calendar access in System Settings to show events.")
                }
            } catch { store.problem(error) }
        }
    }
    func refreshEvents() {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else {
            agenda = []
            return
        }
        let now = Date()
        let q = events.predicateForEvents(
            withStart: now, end: now.addingTimeInterval(7 * 86400), calendars: nil)
        agenda = events.events(matching: q).sorted { $0.startDate < $1.startDate }.prefix(40).map {
            AgendaItem(
                title: $0.title ?? "Event", start: $0.startDate, allDay: $0.isAllDay,
                color: Color(cgColor: $0.calendar.cgColor))
        }
    }
    func record(_ store: Store) {
        if let recorder {
            recorder.stop()
            self.recorder = nil
            store.recording = false
            store.add([.item(recorder.url)], to: store.main, reveal: true)
            return
        }
        Task {
            guard await AVCaptureDevice.requestAccess(for: .audio) else {
                store.showProblem("Allow microphone access in System Settings to record voice memos.")
                return
            }
            do {
                let url = try store.files.generated("Voice Memo.m4a")
                defer { store.files.release(url) }
                let rec = try AVAudioRecorder(
                    url: url,
                    settings: [
                        AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1,
                        AVEncoderBitRateKey: 128000,
                    ])
                guard rec.record() else { throw KnotchError.message("Could not start recording.") }
                recorder = rec
                store.recording = true
                store.tell("mic.fill", "Recording memo")
            } catch { store.problem(error) }
        }
    }
    func snap(_ fraction: CGRect, store: Store) {
        guard AXIsProcessTrusted() else {
            let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
            store.showProblem(
                "Allow Mac Knotch in Privacy & Security → Accessibility to position the previous application’s window."
            )
            return
        }
        guard let previousApp,
            let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
                ?? NSScreen.main
        else { return }
        let app = AXUIElementCreateApplication(previousApp.processIdentifier)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &value) == .success,
            let value
        else {
            store.tell("rectangle", "No active window")
            return
        }
        let win = value as! AXUIElement
        let area = screen.visibleFrame
        var pos = CGPoint(
            x: area.minX + fraction.minX * area.width,
            y: (NSScreen.screens.first?.frame.maxY ?? 0) - area.maxY + fraction.minY * area.height)
        var size = CGSize(width: fraction.width * area.width, height: fraction.height * area.height)
        guard let xy = AXValueCreate(.cgPoint, &pos), let wh = AXValueCreate(.cgSize, &size) else { return }
        _ = AXUIElementSetAttributeValue(win, kAXSizeAttribute as CFString, wh)
        let moved = AXUIElementSetAttributeValue(win, kAXPositionAttribute as CFString, xy)
        let resized = AXUIElementSetAttributeValue(win, kAXSizeAttribute as CFString, wh)
        if moved != .success || resized != .success {
            store.tell("rectangle", "Window cannot resize")
        } else {
            store.closePanel(.snap)
            previousApp.activate()
        }
    }
}

// Read only aggregate interface counters supplied by the kernel.
struct NetworkMeter {
    private var last: [String: (UInt32, UInt32)] = [:]
    private var time = ProcessInfo.processInfo.systemUptime
    var download = 0.0
    var upload = 0.0
    var history = [Double]()
    var series: [Double] {
        let peak = max(1, history.max() ?? 0)
        return history.map { $0 / peak }
    }
    static func rate(_ bytes: Double) -> String {
        if bytes >= 1e9 { return String(format: "%.1f GB/s", bytes / 1e9) }
        if bytes >= 1e6 { return String(format: "%.1f MB/s", bytes / 1e6) }
        if bytes >= 1e5 { return String(format: "%.0f KB/s", bytes / 1e3) }
        if bytes >= 1e3 { return String(format: "%.1f KB/s", bytes / 1e3) }
        return "\(Int(bytes)) B/s"
    }
    mutating func refresh() {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0, let first else { return }
        defer { freeifaddrs(first) }
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = max(0.1, now - time)
        var next: [String: (UInt32, UInt32)] = [:]
        var received = 0.0
        var sent = 0.0
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let node = ptr {
            let info = node.pointee
            ptr = info.ifa_next
            guard info.ifa_addr?.pointee.sa_family == UInt8(AF_LINK), let data = info.ifa_data else {
                continue
            }
            let name = String(cString: info.ifa_name)
            guard name.hasPrefix("en"), info.ifa_flags & UInt32(IFF_UP) != 0 else { continue }
            let counts = data.assumingMemoryBound(to: if_data.self).pointee
            next[name] = (counts.ifi_ibytes, counts.ifi_obytes)
            if let old = last[name] {
                received += Double(counts.ifi_ibytes &- old.0)
                sent += Double(counts.ifi_obytes &- old.1)
            }
        }
        download = received / elapsed
        upload = sent / elapsed
        last = next
        time = now
        history.append(download)
        if history.count > 48 { history.removeFirst(history.count - 48) }
    }
}

import AudioToolbox
import CoreAudio
import Foundation
import Combine

/// The slider owns its displayed value until the last hardware write completes.
/// Only the volume controls observe pointer-rate changes.
@MainActor final class VolumeControl: ObservableObject {
    @Published var value = -1.0
    @Published private(set) var muted = false
    private let io = DispatchQueue(label: "MacKnotch.volume", qos: .userInteractive)
    private var pending: Double?
    private var writing = false
    private var reading = false
    private var generation = 0
    private var lastNotice = -Double.infinity
    private weak var store: Store?
    private var device: AudioDeviceID = 0
    private var listener: AudioObjectPropertyListenerBlock?
    private let write: (Double) -> Void
    private let read: () -> (Double, Bool)?

    init(write: @escaping (Double) -> Void = Output.set,
         read: @escaping () -> (Double, Bool)? = Output.read) {
        self.write = write
        self.read = read
    }

    func start(_ store: Store) {
        self.store = store
        refresh()
    }

    func stop() {
        observe(0)
        store = nil
    }

    private func observe(_ newDevice: AudioDeviceID) {
        guard newDevice != device else { return }
        let selectors = [kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyMute]
        if let listener {
            for selector in selectors {
                var address = Output.address(selector)
                AudioObjectRemovePropertyListenerBlock(device, &address, .main, listener)
            }
        }
        device = newDevice
        listener = nil
        guard newDevice != 0 else { return }
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        listener = block
        for selector in selectors {
            var address = Output.address(selector)
            AudioObjectAddPropertyListenerBlock(newDevice, &address, .main, block)
        }
    }

    func refresh() {
        guard !writing, !reading else { return }
        reading = true
        let revision = generation
        let monitoring = store != nil
        io.async { [weak self, read] in
            let id = monitoring ? Output.device() : 0
            let state = read()
            DispatchQueue.main.async {
                guard let self else { return }
                self.reading = false
                guard self.generation == revision, !self.writing else { return }
                if self.store != nil { self.observe(id) }
                guard let (level, muted) = state else {
                    if self.value != -1 { self.value = -1 }
                    return
                }
                guard abs(self.value - level) > 0.001 || self.muted != muted else { return }
                let initialized = self.value >= 0
                self.value = level
                self.muted = muted
                if initialized { self.notify(final: true) }
            }
        }
    }

    func set(_ level: Double) {
        guard value >= 0, level.isFinite else { return }
        let target = min(1, max(0, level))
        guard target != value else { return }
        generation &+= 1
        value = target
        pending = target
        if !writing { flush() }
    }

    private func flush() {
        guard let target = pending else {
            writing = false
            notify(final: true)
            refresh()
            return
        }
        pending = nil
        writing = true
        notify(final: false)
        let next = DispatchTime.now() + .milliseconds(16)
        io.async { [weak self, write] in
            write(target)
            DispatchQueue.main.asyncAfter(deadline: next) { self?.flush() }
        }
    }

    private func notify(final: Bool) {
        let now = ProcessInfo.processInfo.systemUptime
        guard final || now - lastNotice >= 0.05 else { return }
        lastNotice = now
        store?.showVolume(value, muted: muted)
    }

    func toggleMute() {
        generation &+= 1
        muted.toggle()
        let target = muted
        notify(final: true)
        io.async { [weak self] in
            Output.mute(target)
            DispatchQueue.main.async { self?.refresh() }
        }
    }
}

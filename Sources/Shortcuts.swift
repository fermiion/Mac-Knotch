import AppKit
import Carbon.HIToolbox
import SwiftUI

@MainActor final class Keys {
    static let shared = Keys()
    var recording = false
    var refs: [EventHotKeyRef] = []
    var actions: [UInt32: Tool] = [:]
    var handler: EventHandlerRef?
    var invoke: (Tool) -> Void = { _ in }
    func uninstall() {
        for ref in refs { UnregisterEventHotKey(ref) }
        refs.removeAll()
        actions.removeAll()
        if let handler { RemoveEventHandler(handler) }
        handler = nil
    }
    static func reserved(_ code: UInt32, _ mask: UInt32) -> Bool {
        mask == UInt32(cmdKey) && [12, 13, 46, 4, 43, 29].contains(code)
    }
    func install(_ s: Store) {
        invoke = s.route
        for ref in refs { UnregisterEventHotKey(ref) }
        refs = []
        actions = [:]
        if handler == nil {
            var event = EventTypeSpec(
                eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(
                GetApplicationEventTarget(),
                { _, event, _ in
                    guard let event else { return OSStatus(eventNotHandledErr) }
                    var key = EventHotKeyID()
                    guard
                        GetEventParameter(
                            event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                            nil, MemoryLayout<EventHotKeyID>.size, nil, &key) == noErr,
                        key.signature == 0x5249_4C4C
                    else { return OSStatus(eventNotHandledErr) }
                    let id = key.id
                    DispatchQueue.main.async {
                        if let tool = Keys.shared.actions[id] { Keys.shared.invoke(tool) }
                    }
                    return noErr
                }, 1, &event, nil, &handler)
        }
        var failed: [String] = []
        for (i, t) in Tool.allCases.enumerated() {
            guard let shortcut = s.prefs.shortcuts[t.rawValue] else { continue }
            if Self.reserved(shortcut.code, shortcut.mask) {
                failed.append(t.rawValue)
                continue
            }
            let id = UInt32(i + 1)
            var ref: EventHotKeyRef?
            let result = RegisterEventHotKey(
                shortcut.code, shortcut.mask, EventHotKeyID(signature: 0x5249_4C4C, id: id),
                GetApplicationEventTarget(), 0, &ref)
            if result == noErr, let ref {
                refs.append(ref)
                actions[id] = t
            } else {
                failed.append(t.rawValue)
            }
        }
        s.shortcutError = failed.isEmpty ? "" : "Already in use · " + failed.joined(separator: ", ")
    }
    static let defaults: [String: Shortcut] = [
        Tool.launcher.rawValue: Shortcut(code: 49, mask: UInt32(optionKey), label: "⌥ Space"),
        Tool.clipboard.rawValue: Shortcut(code: 9, mask: UInt32(cmdKey | shiftKey), label: "⇧⌘ V"),
        Tool.home.rawValue: Shortcut(code: 45, mask: UInt32(cmdKey | optionKey), label: "⌥⌘ N"),
        Tool.floating.rawValue: Shortcut(code: 11, mask: UInt32(cmdKey | optionKey), label: "⌥⌘ B"),
        Tool.center.rawValue: Shortcut(code: 8, mask: UInt32(cmdKey | optionKey), label: "⌥⌘ C"),
    ]
    static func read(_ event: NSEvent) -> Shortcut? {
        var label = ""
        var mask: UInt32 = 0
        for (flag, bits, icon) in [
            (NSEvent.ModifierFlags.control, controlKey, "⌃"), (.option, optionKey, "⌥"),
            (.shift, shiftKey, "⇧"), (.command, cmdKey, "⌘"),
        ] where event.modifierFlags.contains(flag) {
            mask |= UInt32(bits)
            label += icon
        }
        guard mask & UInt32(controlKey | optionKey | cmdKey) != 0 else { return nil }
        let specials: [UInt16: String] = [
            49: "Space", 36: "Return", 48: "Tab", 123: "←", 124: "→", 125: "↓", 126: "↑", 51: "Delete",
        ]
        guard let key = specials[event.keyCode] ?? event.charactersIgnoringModifiers?.uppercased(),
            !key.isEmpty
        else { return nil }
        return Shortcut(code: UInt32(event.keyCode), mask: mask, label: label + " " + key)
    }
}
struct KeyEditor: View {
    @EnvironmentObject var s: Store
    @LocalState private var selected: Tool?
    @LocalState private var monitor: Any?
    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        selected = nil
        Keys.shared.recording = false
    }
    func listen(_ tool: Tool) {
        stop()
        selected = tool
        Keys.shared.recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {
                stop()
                return nil
            }
            guard let key = Keys.read(event) else {
                NSSound.beep()
                return nil
            }
            if Keys.reserved(key.code, key.mask) {
                stop()
                if key.code == 12 { return event }
                s.shortcutError = "That shortcut belongs to the Mac app menu."
                return nil
            }
            var keys = s.prefs.shortcuts
            if keys.contains(where: {
                $0.key != tool.rawValue && $0.value.code == key.code && $0.value.mask == key.mask
            }) {
                s.shortcutError = "That combination already belongs to another action."
                stop()
                return nil
            }
            keys[tool.rawValue] = key
            s.prefs.shortcuts = keys
            s.resetKeys()
            stop()
            return nil
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Pill("Load defaults", "keyboard") {
                    stop()
                    s.prefs.shortcuts = Keys.defaults
                    s.resetKeys()
                }
                Pill("Clear all", "xmark", tint: .rose) {
                    stop()
                    s.prefs.shortcuts = [:]
                    s.resetKeys()
                }
            }
            Text("Use ⌘, ⌃ or ⌥ with another key. Esc cancels recording.").foregroundStyle(.secondary)
            if !s.shortcutError.isEmpty { Text(s.shortcutError).foregroundStyle(Color.apricot) }
            ForEach(Tool.allCases) { tool in
                HStack {
                    Image(systemName: tool.icon).foregroundStyle(tool.tint).frame(width: 20)
                    Text(tool.rawValue)
                    Spacer()
                    Button {
                        listen(tool)
                    } label: {
                        Text(
                            selected == tool
                                ? "Press keys…" : s.prefs.shortcuts[tool.rawValue]?.label ?? "Record"
                        )
                        .foregroundStyle(selected == tool ? Color.lemon : Color.iris).frame(
                            width: 105, height: 26
                        ).plate(12)
                    }
                    Glyph("xmark", "Remove", color: .subtle, size: 23) {
                        stop()
                        s.prefs.shortcuts[tool.rawValue] = nil
                        s.resetKeys()
                    }
                }
            }
        }.onDisappear { stop() }
    }
}

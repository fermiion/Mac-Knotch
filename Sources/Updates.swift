import Combine
import Sparkle
import SwiftUI

/// One updater survives closing Settings and is shared by the menu and the window.
@MainActor final class AppUpdates: ObservableObject {
    static let shared = AppUpdates()
    @Published private(set) var canCheck = true
    @Published private(set) var automatic = true
    @Published private(set) var lastCheck: Date?
    private var controller: SPUStandardUpdaterController?

    func start(in menu: NSMenu) {
        guard controller == nil else { return }
        let controller = SPUStandardUpdaterController(
            startingUpdater: false, updaterDelegate: nil, userDriverDelegate: nil)
        self.controller = controller
        let item = NSMenuItem(title: "Check for Updates…",
            action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)), keyEquivalent: "")
        item.target = controller
        menu.insertItem(item, at: 1)
        controller.startUpdater()
        let updater = controller.updater
        updater.publisher(for: \.canCheckForUpdates).assign(to: &$canCheck)
        updater.publisher(for: \.automaticallyChecksForUpdates).assign(to: &$automatic)
        updater.publisher(for: \.lastUpdateCheckDate).assign(to: &$lastCheck)
    }

    func setAutomatic(_ enabled: Bool) {
        controller?.updater.automaticallyChecksForUpdates = enabled
    }

    func check() {
        guard let controller, controller.updater.canCheckForUpdates else { return }
        controller.checkForUpdates(nil)
    }
}

struct UpdateSettings: View {
    @ObservedObject private var updates = AppUpdates.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Cap("Software updates", .iris)
                Spacer()
                Pill("Check for Updates", "arrow.triangle.2.circlepath", tint: .apricot) {
                    updates.check()
                }.disabled(!updates.canCheck)
            }
            Toggle("Automatically check for updates", isOn: Binding(
                get: { updates.automatic }, set: updates.setAutomatic))
            VStack(alignment: .leading, spacing: 3) {
                Text(updates.automatic
                    ? "Checks daily. You choose when to install."
                    : "Use Check for Updates whenever you’re ready.")
                if let date = updates.lastCheck {
                    Text("Last check · \(date.formatted(date: .abbreviated, time: .shortened))")
                }
            }.font(.caption).foregroundStyle(.secondary)
        }
    }
}

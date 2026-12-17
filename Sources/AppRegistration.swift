import CoreServices
import Foundation

/// Refresh only this installation after moving it to Applications or installing an update.
/// Never register a disk image, temporary build, or test fixture as the installed app.
enum AppRegistration {
    static let key = "registeredApplicationBuild"
    static func identifier(for url: URL, build: String, home: URL) -> String? {
        let app = url.standardizedFileURL
        let parent = app.deletingLastPathComponent().path
        guard app.pathExtension == "app", !build.isEmpty,
            parent == "/Applications"
                || parent == home.appendingPathComponent("Applications").standardizedFileURL.path
        else { return nil }
        return "\(app.path)#\(build)"
    }

    static func refreshIfInstalled() {
        let bundle = Bundle.main
        let url = bundle.bundleURL
        guard bundle.bundleIdentifier == "local.macknotch.desktop",
            let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
            let token = identifier(
                for: url, build: build, home: FileManager.default.homeDirectoryForCurrentUser),
            UserDefaults.standard.string(forKey: key) != token
        else { return }
        DispatchQueue.global(qos: .utility).async {
            if refresh(url, register: { LSRegisterURL($0 as CFURL, true) == noErr }, index: requestIndex) {
                UserDefaults.standard.set(token, forKey: key)
            }
        }
    }

    static func refresh(_ app: URL, register: (URL) -> Bool, index: (URL) -> Bool) -> Bool {
        guard register(app) else { return false }
        return index(app)
    }

    private static func requestIndex(_ url: URL) -> Bool {
        let importer = Process()
        importer.executableURL = URL(fileURLWithPath: "/usr/bin/mdimport")
        importer.arguments = ["-i", url.path]
        importer.standardInput = FileHandle.nullDevice
        importer.standardOutput = FileHandle.nullDevice
        importer.standardError = FileHandle.nullDevice
        do {
            try importer.run()
            importer.waitUntilExit()
            return importer.terminationStatus == 0
        } catch { return false }
    }
}

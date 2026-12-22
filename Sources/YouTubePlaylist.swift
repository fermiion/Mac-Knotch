import AppKit

/// Read only links belonging to the playlist on the player's current watch page.
/// No account, network requests, browser scripting or persistent song history.
enum YouTubePlaylist {
    struct Video {
        let id: String
        let list: String
        let index: Int?

        init?(_ url: URL) {
            guard url.scheme == "https",
                  ["youtube.com", "www.youtube.com", "m.youtube.com", "music.youtube.com"].contains(url.host),
                  url.path == "/watch", let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
            else { return nil }
            func field(_ key: String) -> String? { query.first { $0.name == key }?.value }
            guard let video = field("v"), !video.isEmpty, let playlist = field("list"), !playlist.isEmpty else { return nil }
            id = video
            list = playlist
            index = field("index").flatMap(Int.init).flatMap { (1...1_000_000).contains($0) ? $0 : nil }
        }
    }
    struct Link {
        let video: Video
        let title: String
    }

    static func supports(bundle: String, name: String) -> Bool {
        ["com.apple.Safari", "com.google.Chrome", "com.brave.Browser", "com.microsoft.edgemac",
         "company.thebrowser.Browser", "org.mozilla.firefox"].contains(bundle)
            || (["YouTube", "YouTube Music"].contains(name) &&
                (bundle.hasPrefix("com.apple.Safari.WebApp.") || bundle.contains(".app.")))
    }

    static func upcoming(page: Video, pageTitle: String, track: String, links: [Link]) -> [SharedQueue.Song] {
        let rows = links.filter { $0.video.list == page.list && $0.video.index != nil }
        let current = rows.filter { $0.video.id == page.id }
        let positions = Set(current.compactMap { $0.video.index })
        guard let start = page.index ?? (positions.count == 1 ? positions.first : nil),
              !track.isEmpty else { return [] }
        let matches = current.contains {
            $0.video.index == start && SharedQueue.titleMatches($0.title, track)
        }
        guard matches || SharedQueue.titleMatches(pageTitle, track) else { return [] }
        let groups = Dictionary(grouping: rows, by: { $0.video.index })
        if let atStart = groups[start], atStart.contains(where: { $0.video.id != page.id }) { return [] }
        var result: [SharedQueue.Song] = []
        // Do not jump over a missing row or silently substitute a recommendation.
        for index in (start + 1)...(start + 15) {
            guard let group = groups[index], Set(group.map { $0.video.id }).count == 1,
                  let name = group.map({ $0.title.trimmingCharacters(in: .whitespacesAndNewlines) })
                    .first(where: { !$0.isEmpty && $0 != String(index) }) else { break }
            result.append(.init(title: String(name.prefix(512)), artist: "", current: false))
        }
        return result
    }

    static func authorized(for bundle: String, prompt: Bool = false) -> Bool {
        var options: [String: Any] = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt]
        #if compiler(>=6.4.4)
        if #available(macOS 27.3, *) {
            options[kAXTrustedCheckOptionTargetBundleIdentifier as String] = bundle
        }
        #endif
        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    static func read(pid: pid_t, track: String) async -> [SharedQueue.Song] {
        let job = Task.detached(priority: .userInitiated) {
            Reader().songs(pid: pid, track: track)
        }
        return await withTaskCancellationHandler(operation: { await job.value }, onCancel: { job.cancel() })
    }

    struct Reader {
        #if VERIFY
        var fixture: ((AXUIElement) -> [String: Any])?
        #endif
        let deadline = ProcessInfo.processInfo.systemUptime + 2.0
        var expired: Bool { Task.isCancelled || ProcessInfo.processInfo.systemUptime >= deadline }

        func attributes(_ item: AXUIElement, _ names: [String]) -> [String: Any] {
            #if VERIFY
            if let fixture { return fixture(item).filter { names.contains($0.key) } }
            #endif
            var values: CFArray?
            guard !expired, AXUIElementCopyMultipleAttributeValues(item, names as CFArray, [], &values) == .success,
                  let array = values as? [Any] else { return [:] }
            return Dictionary(uniqueKeysWithValues: zip(names, array))
        }

        func url(_ value: Any?) -> URL? {
            if let url = value as? URL { return url }
            return (value as? String).flatMap { URL(string: $0) }
        }

        func songs(pid: pid_t, track: String) -> [SharedQueue.Song] {
            let app = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(app, 0.20)
            let windows = attributes(app, ["AXFocusedWindow", "AXMainWindow"])
            for key in ["AXFocusedWindow", "AXMainWindow"] {
                guard let value = windows[key], CFGetTypeID(value as CFTypeRef) == AXUIElementGetTypeID() else { continue }
                return findPlayer(window: value as! AXUIElement, track: track)
            }
            return []
        }

        func findPlayer(window: AXUIElement, track: String) -> [SharedQueue.Song] {
            var pending = [window]
            for _ in 0..<180 {
                guard !expired, let node = pending.popLast() else { break }
                let data = attributes(node, ["AXRole", "AXChildren", "AXURL", "AXDocument"])
                if data["AXRole"] as? String == "AXWebArea" {
                    guard let page = url(data["AXURL"]).flatMap(Video.init)
                        ?? url(data["AXDocument"]).flatMap(Video.init) else { continue }
                    let web = attributes(node, ["AXTitle", "AXLinks", "AXLinkUIElements"])
                    let title = web["AXTitle"] as? String ?? ""
                    let links = web["AXLinkUIElements"] as? [AXUIElement] ?? web["AXLinks"] as? [AXUIElement] ?? []
                    if !links.isEmpty {
                        let result = upcoming(page: page, pageTitle: title, track: track, links: extract(links, page: page))
                        if !result.isEmpty { return result }
                    }
                    let roots = data["AXChildren"] as? [AXUIElement] ?? []
                    return upcoming(page: page, pageTitle: title, track: track, links: extract(roots, page: page))
                }
                if let children = data["AXChildren"] as? [AXUIElement] {
                    pending.append(contentsOf: children.reversed())
                }
            }
            return []
        }

        func extract(_ roots: [AXUIElement], page: Video) -> [Link] {
            var pending = Array(roots.reversed())
            var rows: [Link] = []
            for _ in 0..<1800 {
                guard !expired, let node = pending.popLast() else { break }
                let data = attributes(node, ["AXRole", "AXURL", "AXTitle", "AXDescription", "AXChildren"])
                let children = data["AXChildren"] as? [AXUIElement] ?? []
                switch data["AXRole"] as? String {
                case "AXLink":
                    guard let address = url(data["AXURL"]), let video = Video(address),
                          video.list == page.list, let index = video.index else { continue }
                    if let start = page.index, !(start...start + 15).contains(index) { continue }
                    let labels = [data["AXTitle"], data["AXDescription"]].compactMap { $0 as? String }
                    let title = labels.first { !$0.isEmpty && $0 != String(index) && !$0.hasPrefix("https://") }
                        ?? linkLabel(children, index: index)
                    rows.append(Link(video: video, title: title))
                case "AXWebArea", "AXTextField", "AXTextArea", "AXButton", "AXImage", "AXStaticText": continue
                default: pending.append(contentsOf: children.reversed())
                }
            }
            return rows
        }

        func linkLabel(_ children: [AXUIElement], index: Int) -> String {
            var pending = Array(children.reversed())
            for _ in 0..<24 {
                guard !expired, let node = pending.popLast() else { break }
                let data = attributes(node, ["AXRole", "AXValue", "AXChildren"])
                if data["AXRole"] as? String == "AXStaticText", let text = data["AXValue"] as? String,
                   !text.isEmpty, text != String(index), text.range(of: #"^[0-9:]+$"#, options: .regularExpression) == nil {
                    return text
                }
                if let nested = data["AXChildren"] as? [AXUIElement] { pending.append(contentsOf: nested.reversed()) }
            }
            return ""
        }
    }
}

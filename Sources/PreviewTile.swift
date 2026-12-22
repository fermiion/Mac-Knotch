import AppKit
import ImageIO
import QuickLookThumbnailing
import SwiftUI

/// Bounded decoded previews for immutable clipboard and tray entries. Copy and export use Entry.image.
@MainActor final class EntryPreview {
    private static let cache: NSCache<NSUUID, EntryPreview> = {
        let cache = NSCache<NSUUID, EntryPreview>()
        cache.countLimit = 80
        cache.totalCostLimit = 20 * 1024 * 1024
        return cache
    }()
    let image: NSImage
    let label: String
    private init(image: NSImage, label: String) {
        self.image = image
        self.label = label
    }
    static func cached(_ entry: Entry) -> EntryPreview? {
        cache.object(forKey: entry.id as NSUUID)
    }
    static func get(_ entry: Entry) -> EntryPreview? {
        guard let bytes = entry.image else { return nil }
        if let preview = cached(entry) { return preview }
        return store(decode(bytes), for: entry)
    }
    static func load(_ entry: Entry) async -> EntryPreview? {
        guard let bytes = entry.image else { return nil }
        if let preview = cached(entry) { return preview }
        let result = await Task.detached(priority: .utility) { decode(bytes) }.value
        guard !Task.isCancelled else { return nil }
        return store(result, for: entry)
    }
    nonisolated private static func decode(_ bytes: Data) -> (CGImage, String)? {
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
            let bitmap = CGImageSourceCreateThumbnailAtIndex(
                source, 0,
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: 512,
                    kCGImageSourceShouldCacheImmediately: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                ] as CFDictionary)
        else { return nil }
        var label = ByteCountFormatter.string(fromByteCount: Int64(bytes.count), countStyle: .file)
        if let metadata = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any],
            let w = metadata[kCGImagePropertyPixelWidth as String] as? Int,
            let h = metadata[kCGImagePropertyPixelHeight as String] as? Int
        {
            label += " · \(w)×\(h)"
        }
        return (bitmap, label)
    }
    private static func store(_ result: (CGImage, String)?, for entry: Entry) -> EntryPreview? {
        guard let (bitmap, label) = result else { return nil }
        let key = entry.id as NSUUID
        let preview = EntryPreview(image: NSImage(cgImage: bitmap, size: .zero), label: label)
        cache.setObject(preview, forKey: key, cost: bitmap.bytesPerRow * bitmap.height)
        return preview
    }
}

struct PreviewTile: View {
    let entry: Entry
    let compact: Bool
    @LocalState private var thumbnail: NSImage?
    @LocalState private var detail = ""
    private static let cache = NSCache<NSString, NSImage>()
    var body: some View {
        VStack(spacing: compact ? 2 : 4) {
            Group {
                if let image = thumbnail ?? EntryPreview.cached(entry)?.image {
                    Image(nsImage: image).resizable().interpolation(.high).scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                } else if entry.image != nil {
                    Image(systemName: "photo").font(.system(size: 32)).foregroundStyle(.secondary)
                } else if compact && entry.kind == .file {
                    Image(systemName: "doc.fill").font(.system(size: 34)).foregroundStyle(.secondary)
                } else if entry.kind == .text || entry.kind == .code {
                    Text(String(entry.value.prefix(300))).font(
                        .system(size: 5, design: entry.kind == .code ? .monospaced : .default)
                    )
                    .multilineTextAlignment(.leading).foregroundStyle(.black)
                    .padding(5).frame(width: 47, height: compact ? 49 : 59, alignment: .topLeading)
                    .background(.white, in: RoundedRectangle(cornerRadius: 4)).clipped()
                } else if entry.kind == .link {
                    Art(tool: .launcher, size: 51, logo: true).overlay(alignment: .bottomTrailing) {
                        Image(systemName: "link.circle.fill").symbolRenderingMode(.palette).foregroundStyle(
                            .white, .blue
                        ).font(.system(size: 19))
                    }
                } else {
                    Thumbnail(entry: entry, side: 52)
                }
            }.frame(width: compact ? 56 : 84, height: compact ? 52 : 68)
                .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
            Text(entry.kind == .image ? (entry.value.isEmpty ? "Image" : entry.value) : entry.title).font(
                .system(size: compact ? 11 : 12, weight: .semibold)
            ).foregroundStyle(.white).lineLimit(1)
                .truncationMode(entry.kind == .file ? .middle : .tail)
            Text(detail.isEmpty ? fallback : detail).font(.system(size: compact ? 9 : 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.64)).lineLimit(1).minimumScaleFactor(0.72)
        }.padding(.horizontal, 5).frame(width: compact ? nil : 122, height: compact ? 86 : 121)
            .frame(maxWidth: compact ? .infinity : nil)
            .task(id: entry.id) { await fetch() }
    }
    var fallback: String {
        if let preview = EntryPreview.cached(entry) { return preview.label }
        if entry.kind == .text || entry.kind == .code { return "\(entry.value.count) characters" }
        if entry.kind == .file {
            let ext = (entry.value as NSString).pathExtension
            return ext.isEmpty ? "File" : ext.uppercased()
        }
        return entry.kind.rawValue
    }
    func fetch() async {
        if entry.image != nil {
            if let preview = await EntryPreview.load(entry), !Task.isCancelled {
                thumbnail = preview.image
                detail = preview.label
            }
            return
        }
        guard entry.kind == .file else { return }
        let url = URL(fileURLWithPath: entry.value, isDirectory: false)
        let values = await Task.detached(priority: .utility) { () -> (String, String) in
            let attrs = try? url.resourceValues(forKeys: [
                .fileSizeKey, .contentModificationDateKey, .isDirectoryKey,
            ])
            let key = url.path + "-\(attrs?.contentModificationDate?.timeIntervalSince1970 ?? 0)"
            if attrs?.isDirectory == true { return (key, "Folder") }
            guard let count = attrs?.fileSize else { return (key, "") }
            var label = ByteCountFormatter.string(fromByteCount: Int64(count), countStyle: .file)
            if let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any],
                let w = props[kCGImagePropertyPixelWidth as String] as? Int,
                let h = props[kCGImagePropertyPixelHeight as String] as? Int
            {
                label += " · \(w)×\(h)"
            }
            return (key, label)
        }.value
        if Task.isCancelled { return }
        detail = values.1
        let key = values.0 as NSString
        if let img = Self.cache.object(forKey: key) {
            thumbnail = img
            return
        }
        let request = QLThumbnailGenerator.Request(
            fileAt: url, size: CGSize(width: 112, height: 112), scale: 2, representationTypes: .thumbnail)
        let result = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request)
        guard !Task.isCancelled else { return }
        let img = result?.nsImage ?? NSWorkspace.shared.icon(forFile: url.path)
        Self.cache.countLimit = 120
        Self.cache.setObject(img, forKey: key)
        thumbnail = img
    }
}

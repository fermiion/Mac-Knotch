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
    static func get(_ entry: Entry) -> EntryPreview? {
        guard let bytes = entry.image else { return nil }
        let key = entry.id as NSUUID
        if let preview = cache.object(forKey: key) { return preview }
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
            let bitmap = CGImageSourceCreateThumbnailAtIndex(
                source, 0,
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: 512,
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
        VStack(spacing: 4) {
            Group {
                if let image = thumbnail ?? EntryPreview.get(entry)?.image {
                    Image(nsImage: image).resizable().interpolation(.high).scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                } else if entry.kind == .text || entry.kind == .code {
                    Text(entry.value).font(
                        .system(size: 5, design: entry.kind == .code ? .monospaced : .default)
                    )
                    .multilineTextAlignment(.leading).foregroundStyle(.black)
                    .padding(5).frame(width: 51, height: 59, alignment: .topLeading)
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
            }.frame(width: compact ? 75 : 84, height: compact ? 61 : 68)
                .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
            Text(entry.kind == .image ? (entry.value.isEmpty ? "Image" : entry.value) : entry.title).font(
                .system(size: 12, weight: .semibold)
            ).foregroundStyle(.white).lineLimit(1)
                .truncationMode(entry.kind == .file ? .middle : .tail)
            Text(detail.isEmpty ? fallback : detail).font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.64)).lineLimit(1).minimumScaleFactor(0.72)
        }.padding(.horizontal, 5).frame(width: compact ? 109 : 122, height: compact ? 108 : 121)
            .task(id: entry.id) { await fetch() }
    }
    var fallback: String {
        if let preview = EntryPreview.get(entry) { return preview.label }
        if entry.kind == .text || entry.kind == .code { return "\(entry.value.count) characters" }
        if let file = entry.file {
            return file.pathExtension.isEmpty ? "Folder" : file.pathExtension.uppercased()
        }
        return entry.kind.rawValue
    }
    func fetch() async {
        guard let url = entry.file else { return }
        let values = await Task.detached(priority: .utility) { () -> (String, String) in
            let attrs = try? url.resourceValues(forKeys: [
                .fileSizeKey, .contentModificationDateKey, .isDirectoryKey,
            ])
            let key = url.path + "-\(attrs?.contentModificationDate?.timeIntervalSince1970 ?? 0)"
            guard attrs?.isDirectory == false, let count = attrs?.fileSize else { return (key, "") }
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
        guard let result = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request),
            !Task.isCancelled
        else { return }
        let img = result.nsImage
        Self.cache.countLimit = 120
        Self.cache.setObject(img, forKey: key)
        thumbnail = img
    }
}

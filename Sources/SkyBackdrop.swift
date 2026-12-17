import AppKit
import SwiftUI

/// Original stippled landscape for the layout editor and motion preview.
/// The real shelf draws glass over the user's existing desktop.
struct SkyBackdrop: View {
    static let sky = illustration()
    var body: some View {
        Image(nsImage: Self.sky).resizable().interpolation(.high).allowsHitTesting(false)
    }
    private static func illustration() -> NSImage {
        let w = 882
        let h = 336
        var pixels = [UInt8](repeating: 255, count: w * h * 4)
        var seed: UInt64 = 194_808_137
        func random() -> Double {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(seed >> 40) / 16_777_216
        }
        func dot(_ x: Int, _ y: Int, _ a: Double) {
            if x < 0 || y < 0 || y >= h || x >= w { return }
            let i = (x + y * w) * 4
            for k in i..<(i + 3) {
                let t = Double(pixels[k])
                pixels[k] = UInt8(clamping: Int(t + (255 - t) * a))
            }
        }
        for y in 0..<h {
            let t = Double(y) / Double(h)
            for x in 0..<w {
                let i = (y * w + x) * 4
                pixels[i] = UInt8(7 + 14 * t)
                pixels[i + 1] = UInt8(15 + 18 * t)
                pixels[i + 2] = UInt8(162 + 77 * sin(t * 2.3))
            }
        }
        for i in 1...86 {
            let x = Int(random() * Double(w))
            let y = Int(random() * Double(h))
            dot(x, y, 0.8)
            if i % 8 == 0 {
                for n in 1...6 {
                    let b = pow(1 - Double(n) / 7, 1.27)
                    for sign in [-1, 1] {
                        dot(x, y + n * sign, b)
                        dot(x + n * sign, y, b * 0.78)
                    }
                }
            }
        }
        func bank(_ x0: Int, _ y0: Int, _ width: Int, _ tall: Double, _ sign: Int) {
            for z in 0..<width {
                let t = Double(z) / Double(width)
                let x = x0 + sign * z
                let y = Double(y0) + tall * (0.73 * t + 0.12 * sin(t * 7.9) + 0.05 * cos(t * 14))
                let wave = tall * (1 - t) * 0.42
                for i in 0..<30 {
                    let k = Double(i) / 30
                    if random() > 0.19 + 0.20 * cos(k * 15.0 + t * 6) { continue }
                    let offset = (k - 0.5) * wave + 2.4 * sin(t * 14 + k * 4)
                    dot(x, Int(y + offset + random() * 1.6), random() * 0.64 + 0.15)
                }
            }
        }
        bank(0, 80, 254, 120, 1)
        bank(w, 42, 241, 114, -1)
        bank(w, 205, 198, 22, -1)
        bank(0, 201, 153, 34, 1)
        func cloud(_ cx: Int, _ cy: Int, _ r: Int) {
            for y in max(0, cy - r)..<min(h, cy + r) {
                for x in max(0, cx - r)..<min(w, cx + r) {
                    let dx = Double(x - cx) / Double(r)
                    let dy = Double(y - cy) / Double(r)
                    let d = dx * dx + dy * dy
                    if d > 1.0 { continue }
                    let b = max(0, 0.46 * dx - 0.76 * dy + 0.24 * sqrt(1 - d))
                    let border = pow(d, 9.0)
                    let groove = 0.12 * cos(0.69 * Double(x) + 0.28 * Double(y) + 5 * sin(dx * 2.8))
                    let p = max(0.01, b * 0.50 + border * 0.27 + groove)
                    if random() < p { dot(x, y, 0.24 + random() * 0.68) }
                }
            }
        }
        for c in [
            (4, 81, 47), (30, 89, 31), (68, 112, 21), (81, 128, 15), (98, 143, 10),
            (874, 44, 52), (838, 73, 34), (804, 98, 19), (789, 108, 12),
            (764, 341, 44), (716, 344, 25), (741, 333, 30), (691, 335, 20), (808, 319, 60),
            (861, 275, 56), (876, 335, 59), (28, 323, 65), (91, 312, 41), (130, 330, 34),
            (157, 337, 20), (199, 339, 12), (69, 350, 51), (521, 338, 19), (551, 335, 38),
            (579, 330, 42), (612, 332, 25), (651, 346, 22),
        ] {
            cloud(c.0, c.1, c.2)
        }
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: w * 4, bitsPerPixel: 32)!
        pixels.withUnsafeBufferPointer { v in rep.bitmapData?.update(from: v.baseAddress!, count: v.count) }
        let image = NSImage(size: NSSize(width: w, height: h))
        image.addRepresentation(rep)
        return image
    }
}

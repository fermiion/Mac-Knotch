import AppKit
import SwiftUI

struct AppIcon: View {
    let ice = Color(red: 0.30, green: 1, blue: 0.92)
    let sky = Color(red: 0.30, green: 0.66, blue: 1)
    let lilac = Color(red: 0.77, green: 0.62, blue: 1)
    let violet = Color(red: 0.41, green: 0.26, blue: 0.98)
    let slate = Color(red: 0.035, green: 0.048, blue: 0.13)
    func silk(_ path: Path, _ colors: [Color], _ a: UnitPoint, _ b: UnitPoint) -> some View {
        path.stroke(
            LinearGradient(colors: colors, startPoint: a, endPoint: b),
            style: StrokeStyle(lineWidth: 106, lineCap: .round, lineJoin: .round)
        )
        .overlay(
            path.stroke(
                LinearGradient(
                    colors: [.white.opacity(0.40), .white.opacity(0)], startPoint: .top, endPoint: .center),
                style: StrokeStyle(lineWidth: 6, lineCap: .round)
            ).offset(y: -42)
        )
        .shadow(color: slate.opacity(0.7), radius: 12, y: 13)
    }
    var body: some View {
        let plate = RoundedRectangle(cornerRadius: 187, style: .continuous)
        ZStack {
            plate.fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.15, green: 0.23, blue: 0.39), slate,
                        Color(red: 0.014, green: 0.02, blue: 0.07),
                    ], startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .overlay(
                RadialGradient(
                    colors: [violet.opacity(0.59), .clear], center: .bottomTrailing, startRadius: 0,
                    endRadius: 610
                ).clipShape(plate)
            )
            .overlay(
                RadialGradient(
                    colors: [ice.opacity(0.25), .clear], center: .topLeading, startRadius: 0, endRadius: 570
                ).clipShape(plate)
            )
            .overlay(
                plate.strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.58), .white.opacity(0.12), .black.opacity(0.6)],
                        startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 8)
            )
            .frame(width: 824, height: 824).shadow(color: .black.opacity(0.31), radius: 20, y: 18)
            Path { p in
                p.move(to: CGPoint(x: 339, y: 101))
                p.addCurve(
                    to: CGPoint(x: 414, y: 181), control1: CGPoint(x: 392, y: 101),
                    control2: CGPoint(x: 352, y: 181))
                p.addLine(to: CGPoint(x: 610, y: 181))
                p.addCurve(
                    to: CGPoint(x: 685, y: 101), control1: CGPoint(x: 670, y: 181),
                    control2: CGPoint(x: 632, y: 101))
            }.fill(Color(red: 0.015, green: 0.021, blue: 0.052))
            let full = Path { p in
                p.move(to: CGPoint(x: 258, y: 709))
                p.addLine(to: CGPoint(x: 258, y: 389))
                p.addCurve(
                    to: CGPoint(x: 385, y: 357), control1: CGPoint(x: 258, y: 304),
                    control2: CGPoint(x: 339, y: 293))
                p.addLine(to: CGPoint(x: 634, y: 680))
                p.addCurve(
                    to: CGPoint(x: 766, y: 631), control1: CGPoint(x: 693, y: 755),
                    control2: CGPoint(x: 766, y: 707))
                p.addLine(to: CGPoint(x: 766, y: 330))
            }
            silk(full, [ice, sky, violet, lilac], .leading, .trailing)
            let rising = Path { p in
                p.move(to: CGPoint(x: 258, y: 709))
                p.addLine(to: CGPoint(x: 385, y: 709))
                p.addCurve(
                    to: CGPoint(x: 490, y: 636), control1: CGPoint(x: 438, y: 709),
                    control2: CGPoint(x: 456, y: 680))
                p.addLine(to: CGPoint(x: 674, y: 393))
                p.addQuadCurve(to: CGPoint(x: 766, y: 330), control: CGPoint(x: 720, y: 330))
            }
            silk(rising, [sky, ice, Color(red: 0.85, green: 1, blue: 0.96)], .bottomLeading, .topTrailing)
        }.frame(width: 1024, height: 1024)
    }
}

try MainActor.assumeIsolated {
    _ = NSApplication.shared
    let dir = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("MacKnotch.iconset")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    for n in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let renderer = ImageRenderer(content: AppIcon())
            renderer.scale = Double(n * scale) / 1024
            guard let cg = renderer.cgImage else { fatalError() }
            let rep = NSBitmapImageRep(cgImage: cg)
            try rep.representation(using: .png, properties: [:])!.write(
                to: dir.appendingPathComponent("icon_\(n)x\(n)\(scale == 1 ? "":"@2x").png"))
        }
    }
}
// Each icon element contains PNG data, prefixed by its four-character type and big-endian length.
func chunk(_ code: String, _ payload: Data) -> Data {
    var head = Data(code.utf8)
    var length = UInt32(8 + payload.count).bigEndian
    withUnsafeBytes(of: &length) { head.append(contentsOf: $0) }
    head.append(payload)
    return head
}
let tempDir = URL(fileURLWithPath: CommandLine.arguments[1])
var elements = Data()
for (code, file) in [
    ("icp4", "16x16"), ("ic11", "16x16@2x"), ("icp5", "32x32"), ("ic12", "32x32@2x"), ("ic07", "128x128"),
    ("ic13", "128x128@2x"), ("ic08", "256x256"), ("ic14", "256x256@2x"), ("ic09", "512x512"),
    ("ic10", "512x512@2x"),
] {
    let fileURL = tempDir.appendingPathComponent("MacKnotch.iconset/icon_\(file).png")
    elements.append(chunk(code, try Data(contentsOf: fileURL)))
}
try chunk("icns", elements).write(to: tempDir.appendingPathComponent("MacKnotch.icns"))

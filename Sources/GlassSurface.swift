import SwiftUI

/// A single material underneath a group of controls. Content stays above it.
struct GlassSurface<Outline: InsettableShape>: View {
    let shape: Outline
    var solid = false
    var interactive = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if solid || reduceTransparency || contrast == .increased {
                shape.fill(Color(white: 0.15))
                    .overlay(shape.strokeBorder(.white.opacity(0.26), lineWidth: 1))
            } else {
                #if compiler(>=6.2)
                    if #available(macOS 26.0, *) {
                        // Keep a graphite base when a window has no backdrop to sample.
                        shape.fill(Color(white: 0.18).opacity(0.68)).glassEffect(
                            interactive && !reduceMotion ? .regular.interactive() : .regular, in: shape)
                    } else {
                        fallback
                    }
                #else
                    fallback
                #endif
            }
        }
        .environment(\.colorScheme, .dark)
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private var fallback: some View {
        shape.fill(.regularMaterial)
            .overlay(shape.strokeBorder(.white.opacity(0.10), lineWidth: 0.7))
    }
}

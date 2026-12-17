import SwiftUI

struct KnotchBackdrop: View {
    var idle = false

    var body: some View {
        GeometryReader { proxy in
            if let image = idle ? Artwork.idleBanner : Artwork.banner {
                Image(nsImage: image).resizable().interpolation(.high)
                    .frame(width: proxy.size.width, height: proxy.size.height)
            } else {
                Color.ink
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

// Components/RemoteImage.swift
// Kairos

import SwiftUI

/// A server photo that fills its frame, over a flat placeholder until it arrives.
struct RemoteImage: View {
    let url: URL?
    let seed: String
    var maxPixelSize = 512
    var contentMode: ContentMode = .fill
    /// Off in the viewer, where Photos shows nothing behind a loading photo.
    var showsPlaceholder = true

    @State private var image: CGImage?

    var body: some View {
        ZStack {
            if image == nil {
                // The mock server has no images, so it shows stand-in artwork; real photos get plain gray.
                if url == nil, LaunchOptions.usesMockServer {
                    GeneratedArtwork(seed: seed)
                } else if showsPlaceholder {
                    Theme.placeholder
                }
            }
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.15), value: image != nil)
        .task(id: url) {
            guard let url else { return }
            image = ImagePipeline.shared.cached(url)
            guard image == nil else { return }
            image = try? await ImagePipeline.shared.image(for: url, maxPixelSize: maxPixelSize)
        }
    }
}

#Preview {
    RemoteImage(url: nil, seed: "preview").frame(width: 200, height: 200).clipped()
}

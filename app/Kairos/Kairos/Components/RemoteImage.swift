// Components/RemoteImage.swift
// Kairos

import SwiftUI

/// A server photo that fills its frame, fading in over generated artwork until it arrives.
struct RemoteImage: View {
    let url: URL?
    let seed: String
    var maxPixelSize = 512
    var contentMode: ContentMode = .fill

    @State private var image: CGImage?

    var body: some View {
        ZStack {
            if image == nil {
                GeneratedArtwork(seed: seed)
                    .opacity(url == nil ? 1 : 0.35)
            }
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: image != nil)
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

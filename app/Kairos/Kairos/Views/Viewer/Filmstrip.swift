// Views/Viewer/Filmstrip.swift
// Kairos

import KairosKit
import SwiftUI

/// The scrubbable row of thumbnails under the viewer, the current photo wider than the rest.
struct Filmstrip: View {
    let items: [PhotoItem]
    let currentID: PhotoItem.ID?
    let thumbnailURL: (PhotoItem) -> URL?
    let select: (PhotoItem.ID) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 2) {
                    ForEach(items) { item in
                        let isCurrent = item.id == currentID
                        RemoteImage(url: thumbnailURL(item), seed: item.id, maxPixelSize: 160)
                            .frame(width: isCurrent ? 44 * max(item.aspectRatio, 0.6) : 30, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                            .padding(.horizontal, isCurrent ? 4 : 0)
                            .id(item.id)
                            .onTapGesture { select(item.id) }
                    }
                }
                // Keeps the end thumbnails clear of the capsule's rounded ends.
                .padding(.horizontal, 22)
                .animation(.snappy(duration: 0.25), value: currentID)
            }
            .scrollIndicators(.hidden)
            .frame(height: 52)
            .onChange(of: currentID, initial: true) { _, id in
                withAnimation(.snappy) { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }
}

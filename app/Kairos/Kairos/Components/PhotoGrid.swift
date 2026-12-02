// Components/PhotoGrid.swift
// Kairos

import KairosKit
import SwiftUI

/// Edge-to-edge square tiles, two points apart, opening the viewer on tap.
struct PhotoGrid: View {
    let items: [PhotoItem]
    let columns: Int
    let thumbnailURL: (PhotoItem) -> URL?
    let open: (PhotoItem) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: columns), spacing: 2) {
            ForEach(items) { item in
                PhotoTile(item: item, url: thumbnailURL(item), showsBadges: columns <= 8)
                    .onTapGesture { open(item) }
            }
        }
    }
}

/// Pinch (or ⌘+ / ⌘−) to change how many photos fit across, like Photos.
struct GridZoomGesture: ViewModifier {
    let zoomIn: () -> Void
    let zoomOut: () -> Void
    @State private var applied: CGFloat = 1

    func body(content: Content) -> some View {
        content.simultaneousGesture(
            MagnifyGesture()
                .onChanged { value in
                    // One column per 25% of pinch, so a long pinch steps several times.
                    if value.magnification / applied > 1.25 {
                        applied = value.magnification
                        withAnimation(.snappy) { zoomIn() }
                    } else if value.magnification / applied < 0.8 {
                        applied = value.magnification
                        withAnimation(.snappy) { zoomOut() }
                    }
                }
                .onEnded { _ in applied = 1 }
        )
    }
}

#Preview {
    ScrollView {
        PhotoGrid(items: MockData.items, columns: 5, thumbnailURL: { _ in nil }, open: { _ in })
    }
    .frame(width: 500, height: 500)
}

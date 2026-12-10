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

/// Pinch to change how many photos fit across, like Photos: the grid follows the fingers from where the pinch
/// started, then settles on the nearest column count.
struct GridZoomGesture: ViewModifier {
    let columns: Int
    let range: ClosedRange<Int>
    let setColumns: (Int, UnitPoint) -> Void
    @GestureState(resetTransaction: Transaction(animation: .snappy(duration: 0.3))) private var magnification: CGFloat = 1
    @State private var anchor: UnitPoint = .center

    func body(content: Content) -> some View {
        content
            .scaleEffect(liveScale, anchor: anchor)
            .simultaneousGesture(
                MagnifyGesture(minimumScaleDelta: 0.02)
                    .updating($magnification) { value, state, _ in state = value.magnification }
                    .onChanged { anchor = $0.startAnchor }
                    .onEnded { value in
                        let target = Self.columns(after: value.magnification, from: columns, in: range)
                        guard target != columns else { return }
                        withAnimation(.snappy(duration: 0.3)) { setColumns(target, value.startAnchor) }
                    }
            )
    }

    /// Follows the fingers as far as the narrowest and widest grids, with a little give past them.
    private var liveScale: CGFloat {
        let smallest = CGFloat(columns) / CGFloat(range.upperBound)
        let largest = CGFloat(columns) / CGFloat(range.lowerBound)
        return min(max(magnification, smallest * 0.9), largest * 1.1)
    }

    /// At scale m the tiles are m times wider, so about columns / m of them fit.
    static func columns(after magnification: CGFloat, from current: Int, in range: ClosedRange<Int>) -> Int {
        let target = Int((CGFloat(current) / magnification).rounded())
        return min(max(target, range.lowerBound), range.upperBound)
    }
}

#Preview {
    ScrollView {
        PhotoGrid(items: MockData.items, columns: 5, thumbnailURL: { _ in nil }, open: { _ in })
    }
    .frame(width: 500, height: 500)
}

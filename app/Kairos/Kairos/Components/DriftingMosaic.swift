// Components/DriftingMosaic.swift
// Kairos

import SwiftUI

/// Columns of photo tiles drifting past at different speeds, behind sign-in.
struct DriftingMosaic: View {
    var columns = 7
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width / CGFloat(columns)
            let tile = width - 6
            let rows = Int(proxy.size.height / width) + 3
            TimelineView(.animation(paused: reduceMotion)) { context in
                let time = context.date.timeIntervalSinceReferenceDate
                HStack(alignment: .top, spacing: 6) {
                    ForEach(0..<columns, id: \.self) { column in
                        let speed = 8 + Double(column % 3) * 5
                        let shift = CGFloat((time * speed).truncatingRemainder(dividingBy: Double(width)))
                        VStack(spacing: 6) {
                            ForEach(0..<rows, id: \.self) { row in
                                GeneratedArtwork(seed: "mosaic-\(column)-\(row)")
                                    .frame(width: tile, height: tile)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }
                        .offset(y: (column.isMultiple(of: 2) ? -shift : shift - width))
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            }
        }
        .clipped()
        .drawingGroup()
    }
}

#Preview {
    DriftingMosaic().frame(width: 600, height: 400)
}

// DesignSystem/GeneratedArtwork.swift
// Kairos
//
// Stand-in photo content for previews, the mock server and photos without a thumbnail.
// Its colors are content, not chrome, so they come from the seed rather than Theme.

import SwiftUI

struct GeneratedArtwork: View {
    let seed: String

    var body: some View {
        let palette = Self.palette(for: seed)
        MeshGradient(width: 3, height: 3, points: Self.points(for: seed), colors: palette)
    }

    private static func hash(_ seed: String) -> UInt64 {
        // FNV-1a: stable across launches, unlike Hasher.
        seed.utf8.reduce(14_695_981_039_346_656_037) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
    }

    private static func palette(for seed: String) -> [Color] {
        let value = hash(seed)
        let base = Double(value % 360) / 360
        return (0..<9).map { index in
            let shift = Double((value >> (index * 3)) % 7) / 40
            let hue = (base + shift + (index.isMultiple(of: 2) ? 0.06 : -0.04)).truncatingRemainder(dividingBy: 1)
            let brightness = 0.55 + Double((value >> (index * 5)) % 4) / 10
            return Color(hue: hue < 0 ? hue + 1 : hue, saturation: 0.55, brightness: brightness)
        }
    }

    private static func points(for seed: String) -> [SIMD2<Float>] {
        let value = hash(seed)
        let wobbleX = Float(value % 30) / 100 + 0.35
        let wobbleY = Float((value >> 8) % 30) / 100 + 0.35
        return [[0, 0], [0.5, 0], [1, 0],
                [0, 0.5], [wobbleX, wobbleY], [1, 0.5],
                [0, 1], [0.5, 1], [1, 1]]
    }
}

#Preview {
    LazyVGrid(columns: Array(repeating: GridItem(spacing: 2), count: 4), spacing: 2) {
        ForEach(0..<16) { GeneratedArtwork(seed: "\($0)").aspectRatio(1, contentMode: .fit) }
    }
    .frame(width: 400)
}

// DesignSystem/Glass.swift
// Kairos
//
// Floating chrome over photos: Liquid Glass where the OS has it, a material before that.

import SwiftUI

extension View {
    func glassSurface<S: Shape>(in shape: S) -> some View {
        modifier(GlassSurface(shape: shape))
    }
}

private struct GlassSurface<S: Shape>: ViewModifier {
    let shape: S

    func body(content: Content) -> some View {
        if #available(macOS 26, iOS 26, *) {
            content.glassEffect(.regular.interactive(), in: shape)
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(Theme.border.opacity(0.5), lineWidth: 0.5))
        }
    }
}

#Preview {
    ZStack {
        GeneratedArtwork(seed: "glass")
        Text("Glass").padding().glassSurface(in: Capsule())
    }
    .frame(width: 300, height: 200)
}

// Views/Viewer/ZoomablePhoto.swift
// Kairos

import KairosKit
import SwiftUI

/// One photo fitted to the screen: pinch or double-tap to zoom, drag to pan while zoomed.
struct ZoomablePhoto: View {
    let item: PhotoItem
    let url: URL?
    let onZoomChange: (Bool) -> Void

    @State private var scale: CGFloat = 1
    @State private var settledScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var settledOffset: CGSize = .zero

    var body: some View {
        RemoteImage(url: url, seed: item.id, maxPixelSize: PhotoViewerModel.imagePixelSize, contentMode: .fit, showsPlaceholder: false)
            .aspectRatio(item.aspectRatio, contentMode: .fit)
            .scaleEffect(scale)
            .offset(offset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(magnify.simultaneously(with: settledScale > 1 ? pan : nil))
            .onTapGesture(count: 2) { toggleZoom() }
            .overlay(alignment: .center) {
                if item.kind == .clip {
                    Image(systemName: "play.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(Theme.onPhoto)
                        .frame(width: 72, height: 72)
                        .glassSurface(in: Circle())
                }
            }
    }

    private var magnify: some Gesture {
        MagnifyGesture()
            .onChanged { value in scale = max(0.8, settledScale * value.magnification) }
            .onEnded { _ in settle(scale: min(max(scale, 1), 5)) }
    }

    private var pan: some Gesture {
        DragGesture()
            .onChanged { value in
                offset = CGSize(width: settledOffset.width + value.translation.width,
                                height: settledOffset.height + value.translation.height)
            }
            .onEnded { _ in settledOffset = offset }
    }

    private func toggleZoom() {
        settle(scale: settledScale > 1 ? 1 : 2.5)
    }

    private func settle(scale target: CGFloat) {
        withAnimation(.spring(duration: 0.35, bounce: 0.15)) {
            scale = target
            if target == 1 {
                offset = .zero
                settledOffset = .zero
            }
        }
        settledScale = target
        onZoomChange(target > 1)
    }
}

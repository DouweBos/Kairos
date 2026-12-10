// Views/Viewer/PhotoViewerModel.swift
// Kairos
//
// Which photos the full-screen viewer pages through, and which one is showing.

import Foundation
import KairosKit
import Observation

@MainActor
@Observable
final class PhotoViewerModel {
    private(set) var items: [PhotoItem] = []
    private(set) var currentID: PhotoItem.ID?
    private(set) var showsInfo = false
    private(set) var isZoomed = false
    @ObservationIgnored private var client: (any PlexServerClientProtocol)?

    static let imagePixelSize = 2560

    var isPresented: Bool { currentID != nil }
    var current: PhotoItem? { items.first { $0.id == currentID } }
    var index: Int? { items.firstIndex { $0.id == currentID } }

    func present(_ item: PhotoItem, in items: [PhotoItem], client: any PlexServerClientProtocol) {
        self.client = client
        self.items = items.filter { $0.kind != .album }
        showsInfo = false
        isZoomed = false
        currentID = item.id
        prefetchNeighbors()
    }

    func show(_ id: PhotoItem.ID?) {
        guard let id, id != currentID else { return }
        isZoomed = false
        currentID = id
        prefetchNeighbors()
    }

    /// Loads the photos either side so swiping lands on a finished image, as in Photos.
    private func prefetchNeighbors() {
        guard let index else { return }
        for offset in [1, -1, 2] where items.indices.contains(index + offset) {
            if let url = imageURL(for: items[index + offset]) {
                ImagePipeline.shared.prefetch(url, maxPixelSize: Self.imagePixelSize)
            }
        }
    }

    func step(_ offset: Int) {
        guard let index, items.indices.contains(index + offset) else { return }
        show(items[index + offset].id)
    }

    func toggleInfo() {
        showsInfo.toggle()
    }

    func setZoomed(_ zoomed: Bool) {
        isZoomed = zoomed
    }

    func dismiss() {
        currentID = nil
        showsInfo = false
    }

    func imageURL(for item: PhotoItem) -> URL? {
        client?.imageURL(for: item, maxPixelSize: Self.imagePixelSize)
    }

    func thumbnailURL(for item: PhotoItem) -> URL? {
        client?.thumbnailURL(for: item, size: 120)
    }
}

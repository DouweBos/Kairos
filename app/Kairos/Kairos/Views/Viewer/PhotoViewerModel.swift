// Views/Viewer/PhotoViewerModel.swift
// Kairos
//
// Which photos the full-screen viewer pages through, and which one is showing.

import CoreGraphics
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
    /// Camera and file facts for the current photo, once fetched.
    private(set) var details: PhotoDetails?
    /// The current photo as loaded, for sharing.
    private(set) var currentImage: CGImage?
    /// Called after a favorite changes, so the library shows it too.
    @ObservationIgnored var didChangeFavorite: ((PhotoItem) -> Void)?
    @ObservationIgnored private var client: (any PlexServerClientProtocol)?
    @ObservationIgnored private var currentTask: Task<Void, Never>?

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
        didChangeCurrent()
    }

    func show(_ id: PhotoItem.ID?) {
        guard let id, id != currentID else { return }
        isZoomed = false
        currentID = id
        didChangeCurrent()
    }

    private func didChangeCurrent() {
        prefetchNeighbors()
        details = nil
        currentImage = nil
        currentTask?.cancel()
        guard let item = current, let client else { return }
        let url = imageURL(for: item)
        currentTask = Task {
            async let details = try? client.details(of: item)
            if let url { currentImage = try? await ImagePipeline.shared.image(for: url, maxPixelSize: Self.imagePixelSize) }
            let fetched = await details
            guard !Task.isCancelled else { return }
            self.details = fetched
        }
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

    func showInfo() {
        showsInfo = true
    }

    func hideInfo() {
        showsInfo = false
    }

    /// Updates at once and puts it back if Plex refuses.
    func toggleFavorite() async {
        guard let index, let client else { return }
        let item = items[index]
        let changed = item.withFavorite(!item.isFavorite)
        replace(changed)
        do {
            try await client.setFavorite(changed.isFavorite, for: changed)
            didChangeFavorite?(changed)
        } catch {
            replace(item)
        }
    }

    private func replace(_ item: PhotoItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index] = item
    }

    func setZoomed(_ zoomed: Bool) {
        isZoomed = zoomed
    }

    func dismiss() {
        currentTask?.cancel()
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

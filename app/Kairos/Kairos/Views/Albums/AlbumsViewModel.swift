// Views/Albums/AlbumsViewModel.swift
// Kairos

import Foundation
import KairosKit
import Observation

@MainActor
@Observable
final class AlbumsViewModel {
    private(set) var albums: [PhotoItem] = []
    private(set) var contents: [PhotoItem.ID: [PhotoItem]] = [:]
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    let client: any PlexServerClientProtocol

    init(client: any PlexServerClientProtocol) {
        self.client = client
    }

    func refresh(in library: PhotoLibrary?) async {
        guard let library else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            albums = try await client.albums(in: library)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadContents(of album: PhotoItem) async {
        guard contents[album.id] == nil else { return }
        do {
            contents[album.id] = try await client.children(of: album)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func thumbnailURL(for item: PhotoItem, size: Int = 360) -> URL? {
        client.thumbnailURL(for: item, size: size)
    }

    func dismissError() {
        errorMessage = nil
    }
}

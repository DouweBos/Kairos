// Views/Library/LibraryViewModel.swift
// Kairos

import Foundation
import KairosKit
import Observation

@MainActor
@Observable
final class LibraryViewModel {
    private(set) var libraries: [PhotoLibrary] = []
    private(set) var selectedLibrary: PhotoLibrary?
    private(set) var items: [PhotoItem] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private var page: PhotoPage?

    let client: any PlexServerClientProtocol
    private let pageSize = 100

    init(client: any PlexServerClientProtocol) {
        self.client = client
    }

    var serverName: String { client.server.name }

    func refresh() async {
        isLoading = true
        defer { isLoading = false }
        do {
            libraries = try await client.photoLibraries()
            let selected = libraries.first { $0.id == selectedLibrary?.id } ?? libraries.first
            if let selected { await load(selected) } else { items = [] }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func select(_ library: PhotoLibrary) async {
        guard library != selectedLibrary else { return }
        await load(library)
    }

    /// Fetches the next page once the grid nears `item`.
    func loadMoreIfNeeded(after item: PhotoItem) async {
        guard let page, page.hasMore, !isLoading, let library = selectedLibrary,
              items.suffix(20).contains(where: { $0.id == item.id }) else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let next = try await client.items(in: library, start: items.count, size: pageSize)
            items += next.items
            self.page = next
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func thumbnailURL(for item: PhotoItem) -> URL? {
        client.thumbnailURL(for: item, size: 360)
    }

    func dismissError() {
        errorMessage = nil
    }

    private func load(_ library: PhotoLibrary) async {
        selectedLibrary = library
        errorMessage = nil
        do {
            let first = try await client.items(in: library, start: 0, size: pageSize)
            items = first.items
            page = first
        } catch {
            items = []
            errorMessage = error.localizedDescription
        }
    }
}

// Views/Library/LibraryViewModel.swift
// Kairos
//
// The selected library as one timeline, grouped into years, months and days.

import Foundation
import KairosKit
import Observation

@MainActor
@Observable
final class LibraryViewModel {
    enum Scale: String, CaseIterable {
        case years, months, all

        var title: String {
            switch self {
            case .years: "Years"
            case .months: "Months"
            case .all: "All Photos"
            }
        }
    }

    enum SortOrder: String, CaseIterable, Identifiable {
        case added, captured
        var id: Self { self }
        var title: String { self == .added ? "Added" : "Captured" }
        var systemImage: String { self == .added ? "clock" : "camera" }
    }

    enum Filter: String, CaseIterable, Identifiable {
        case all, favorites, photos, videos
        var id: Self { self }
        var title: String {
            switch self {
            case .all: "All Items"
            case .favorites: "Favorites"
            case .photos: "Photos"
            case .videos: "Videos"
            }
        }
        var systemImage: String {
            switch self {
            case .all: "square.grid.3x3"
            case .favorites: "heart"
            case .photos: "photo"
            case .videos: "video"
            }
        }
    }

    private(set) var libraries: [PhotoLibrary] = []
    private(set) var selectedLibrary: PhotoLibrary?
    private(set) var items: [PhotoItem] = [] {
        didSet { regroup() }
    }
    private(set) var years: [PhotoGroup] = []
    private(set) var months: [PhotoGroup] = []
    private(set) var onThisDay: [PhotoItem] = []
    /// What the grid shows, oldest first, after the sort and filter; also what the viewer swipes through.
    private(set) var timeline: [PhotoItem] = []
    private(set) var sortOrder: SortOrder = .captured
    private(set) var filter: Filter = .all
    /// Bumped when the Library tab is tapped again, to jump back to the newest photos.
    private(set) var scrollToNewestRequest = 0
    /// The dates on screen in All Photos, shown under the title.
    private(set) var visibleDates: String?
    private(set) var isLoading = false
    private(set) var totalCount = 0
    private(set) var errorMessage: String?
    private(set) var scale: Scale = .all
    private(set) var columnCount = LibraryViewModel.defaultColumns
    /// The month the grid should scroll to after picking one in Months or Years.
    private(set) var scrollTarget: Date?

    let client: any PlexServerClientProtocol
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var arrivalsTask: Task<Void, Never>?
    private let pageSize = 200

    #if os(macOS)
    static let columnRange = 3...12
    static let defaultColumns = 6
    #else
    static let columnRange = 1...9
    static let defaultColumns = 5
    #endif

    init(client: any PlexServerClientProtocol) {
        self.client = client
    }

    var serverName: String { client.server.name }
    var locatedItems: [PhotoItem] { items.filter { $0.location != nil } }

    func refresh() async {
        errorMessage = nil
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

    func setScale(_ scale: Scale) {
        self.scale = scale
    }

    /// Opens All Photos at the month a Months or Years card stands for.
    func reveal(_ date: Date) {
        scrollTarget = Calendar.current.dateInterval(of: .month, for: date)?.start
        sortOrder = .captured
        rebuildTimeline()
        scale = .all
    }

    func setSortOrder(_ order: SortOrder) {
        sortOrder = order
        rebuildTimeline()
    }

    func setFilter(_ filter: Filter) {
        self.filter = filter
        rebuildTimeline()
    }

    func scrollToNewest() {
        scale = .all
        scrollToNewestRequest += 1
    }

    func setVisibleDates(_ text: String?) {
        guard text != visibleDates else { return }
        visibleDates = text
    }

    var hasVideos: Bool { items.contains { $0.kind == .clip } }

    func didReveal() {
        scrollTarget = nil
    }

    func setColumns(_ count: Int) {
        columnCount = min(max(count, Self.columnRange.lowerBound), Self.columnRange.upperBound)
    }

    func zoomIn() {
        columnCount = max(Self.columnRange.lowerBound, columnCount - 1)
    }

    func zoomOut() {
        columnCount = min(Self.columnRange.upperBound, columnCount + 1)
    }

    func thumbnailURL(for item: PhotoItem, size: Int = 360) -> URL? {
        client.thumbnailURL(for: item, size: size)
    }

    /// Plex scans in the background, so new uploads are looked for a few times after it's asked to.
    func watchForNewItems() {
        arrivalsTask?.cancel()
        arrivalsTask = Task {
            for delay in [3, 10, 30] {
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                await pickUpNewItems()
            }
        }
    }

    /// Adds what Plex added since the last load, without reloading the whole timeline.
    func pickUpNewItems() async {
        guard let library = selectedLibrary, !isLoading else { return }
        guard let page = try? await client.recentlyAdded(in: library, count: pageSize),
              selectedLibrary == library, !isLoading, page.totalSize != totalCount else { return }
        let known = Set(items.map(\.id))
        let arrivals = page.items.filter { !known.contains($0.id) }
        totalCount = page.totalSize
        if items.count + arrivals.count < page.totalSize {
            // More arrived than one page holds, or Plex ignored the sort; a full load catches up either way.
            await load(library)
        } else if !arrivals.isEmpty {
            items += arrivals
        }
    }

    /// Takes in a change made elsewhere, such as a favorite set in the viewer.
    func update(_ item: PhotoItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index] = item
    }

    func dismissError() {
        errorMessage = nil
    }

    /// Shows the first page at once, then pulls in the rest so the timeline covers the whole library.
    private func load(_ library: PhotoLibrary) async {
        loadTask?.cancel()
        selectedLibrary = library
        isLoading = true
        do {
            let first = try await client.items(in: library, start: 0, size: pageSize)
            items = first.items
            totalCount = first.totalSize
            loadTask = Task { await loadRemaining(library, after: first) }
            if !first.hasMore { isLoading = false }
        } catch {
            items = []
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    private func loadRemaining(_ library: PhotoLibrary, after first: PhotoPage) async {
        defer { if !Task.isCancelled { isLoading = false } }
        var page = first
        while page.hasMore, !Task.isCancelled {
            do {
                page = try await client.items(in: library, start: page.start + page.items.count, size: pageSize)
                guard !Task.isCancelled, selectedLibrary == library else { return }
                items += page.items
            } catch {
                errorMessage = error.localizedDescription
                return
            }
        }
    }

    private func regroup() {
        let photos = items.filter { $0.kind != .album }
        years = PhotoTimeline.group(photos, by: .years)
        months = PhotoTimeline.group(photos, by: .months)
        onThisDay = PhotoTimeline.onThisDay(photos)
        rebuildTimeline()
    }

    private func rebuildTimeline() {
        let shown = items.filter { item in
            switch filter {
            case .all: item.kind != .album
            case .favorites: item.kind != .album && item.isFavorite
            case .photos: item.kind == .photo
            case .videos: item.kind == .clip
            }
        }
        let date: (PhotoItem) -> Date = { item in
            (self.sortOrder == .added ? item.addedAt : item.takenAt) ?? .distantPast
        }
        timeline = shown.sorted { date($0) < date($1) }
    }
}

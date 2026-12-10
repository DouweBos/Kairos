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

    private(set) var libraries: [PhotoLibrary] = []
    private(set) var selectedLibrary: PhotoLibrary?
    private(set) var items: [PhotoItem] = [] {
        didSet { regroup() }
    }
    private(set) var years: [PhotoGroup] = []
    private(set) var months: [PhotoGroup] = []
    private(set) var onThisDay: [PhotoItem] = []
    private(set) var isLoading = false
    private(set) var totalCount = 0
    private(set) var errorMessage: String?
    private(set) var scale: Scale = .all
    private(set) var columnCount = LibraryViewModel.defaultColumns
    /// The month the grid should scroll to after picking one in Months or Years.
    private(set) var scrollTarget: Date?

    let client: any PlexServerClientProtocol
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    private let pageSize = 200

    #if os(macOS)
    static let columnRange = 3...12
    static let defaultColumns = 6
    #else
    static let columnRange = 1...9
    static let defaultColumns = 4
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
        scale = .all
    }

    func didReveal() {
        scrollTarget = nil
    }

    /// Every photo in timeline order, which is what the viewer swipes through.
    var timeline: [PhotoItem] { months.flatMap(\.items) }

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
    }
}

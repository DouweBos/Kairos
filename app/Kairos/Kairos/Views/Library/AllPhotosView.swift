// Views/Library/AllPhotosView.swift
// Kairos
//
// Every photo in one edge-to-edge grid, oldest at the top and opening at the newest, like Photos.

import KairosKit
import SwiftUI

struct AllPhotosView: View {
    @Environment(LibraryViewModel.self) private var viewModel
    @Environment(PhotoViewerModel.self) private var viewer
    @Environment(SyncViewModel.self) private var sync
    @State private var position = ScrollPosition(edge: .bottom)
    @State private var geometry: ScrollGeometry?
    /// Where the pinch was, as a fraction of the content, so the grid can settle back under the fingers.
    @State private var pinchAnchor: (fraction: CGFloat, viewportY: CGFloat)?

    private static let spacing: CGFloat = 2

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                // One flat grid keeps every row the same height, so the scroll indicator can be dragged anywhere.
                LazyVGrid(columns: columns, spacing: Self.spacing) {
                    ForEach(viewModel.timeline) { item in
                        PhotoTile(item: item, url: viewModel.thumbnailURL(for: item), showsBadges: viewModel.columnCount <= 8)
                            .id(item.id)
                            .onTapGesture { viewer.present(item, in: viewModel.timeline, client: viewModel.client) }
                    }
                }
                footer
            }
            .scrollPosition($position)
            .defaultScrollAnchor(.bottom)
            .onScrollGeometryChange(for: ScrollGeometry.self) { $0 } action: { old, new in
                geometry = new
                viewModel.setVisibleDates(visibleDates(in: new))
                if let anchor = pinchAnchor, new.contentSize.height != old.contentSize.height {
                    pinchAnchor = nil
                    position.scrollTo(y: anchor.fraction * new.contentSize.height - anchor.viewportY)
                }
            }
            .modifier(GridZoomGesture(columns: viewModel.columnCount, range: LibraryViewModel.columnRange, setColumns: zoom))
            .refreshable { await viewModel.refresh() }
            .onChange(of: viewModel.scrollToNewestRequest) {
                withAnimation(.snappy) { position.scrollTo(edge: .bottom) }
            }
            .onChange(of: viewModel.scrollTarget, initial: true) { _, target in
                guard let target else { return }
                if let item = viewModel.timeline.first(where: { ($0.takenAt ?? .distantPast) >= target }) {
                    proxy.scrollTo(item.id, anchor: .top)
                }
                viewModel.didReveal()
            }
            .onDisappear { viewModel.setVisibleDates(nil) }
        }
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: Self.spacing), count: viewModel.columnCount)
    }

    private func zoom(to columns: Int, around anchor: UnitPoint) {
        if let geometry, geometry.contentSize.height > 0 {
            let viewportY = anchor.y * geometry.containerSize.height
            pinchAnchor = ((geometry.contentOffset.y + viewportY) / geometry.contentSize.height, viewportY)
        }
        viewModel.setColumns(columns)
    }

    /// Rows are all one height, so the photos on screen follow from the scroll offset alone.
    private func visibleDates(in geometry: ScrollGeometry) -> String? {
        let items = viewModel.timeline
        let count = CGFloat(viewModel.columnCount)
        guard !items.isEmpty, geometry.containerSize.width > 0 else { return nil }
        let pitch = (geometry.containerSize.width - Self.spacing * (count - 1)) / count + Self.spacing
        let rect = geometry.visibleRect
        let first = min(items.count - 1, max(0, Int(rect.minY / pitch) * Int(count)))
        let last = min(items.count - 1, max(first, Int(rect.maxY / pitch + 1) * Int(count) - 1))
        let dates = items[first...last].compactMap { viewModel.sortOrder == .added ? $0.addedAt : $0.takenAt }
        guard let start = dates.min(), let end = dates.max() else { return nil }
        if Calendar.current.isDate(start, inSameDayAs: end) { return start.formatted(.dateTime.month(.abbreviated).day().year()) }
        return (start..<end).formatted(.interval.month(.abbreviated).day().year())
    }

    private var footer: some View {
        VStack(spacing: Theme.Spacing.xs) {
            if viewModel.isLoading { ProgressView().controlSize(.small) }
            Text("\(viewModel.timeline.count.formatted()) Photos & Videos")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            // Where Photos shows iCloud sync status.
            Text([viewModel.serverName, sync.statusLine].compactMap { $0 }.joined(separator: " \u{00B7} "))
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)
                .contentTransition(.numericText())
        }
        .padding(.top, Theme.Spacing.xl)
        .padding(.bottom, 96)
    }
}

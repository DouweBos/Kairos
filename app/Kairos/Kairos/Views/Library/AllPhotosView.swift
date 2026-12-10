// Views/Library/AllPhotosView.swift
// Kairos
//
// Every photo, oldest at the top and opening at the newest like Photos, under month headers that float in glass.

import KairosKit
import SwiftUI

struct AllPhotosView: View {
    @Environment(LibraryViewModel.self) private var viewModel
    @Environment(PhotoViewerModel.self) private var viewer
    @State private var position = ScrollPosition(edge: .bottom)
    @State private var geometry: ScrollGeometry?
    /// Where the pinch was, as a fraction of the content, so the grid can settle back under the fingers.
    @State private var pinchAnchor: (fraction: CGFloat, viewportY: CGFloat)?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                // One grid for every month keeps rows a fixed height, so the scroll indicator can be dragged anywhere.
                LazyVGrid(columns: columns, spacing: 2, pinnedViews: [.sectionHeaders]) {
                    ForEach(viewModel.months) { month in
                        Section {
                            ForEach(month.items) { item in
                                PhotoTile(item: item, url: viewModel.thumbnailURL(for: item), showsBadges: viewModel.columnCount <= 8)
                                    .onTapGesture { viewer.present(item, in: viewModel.timeline, client: viewModel.client) }
                            }
                        } header: {
                            header(for: month).id(month.start)
                        }
                    }
                }
                footer
            }
            .scrollPosition($position)
            .defaultScrollAnchor(.bottom)
            .onScrollGeometryChange(for: ScrollGeometry.self) { $0 } action: { old, new in
                geometry = new
                if let anchor = pinchAnchor, new.contentSize.height != old.contentSize.height {
                    pinchAnchor = nil
                    position.scrollTo(y: anchor.fraction * new.contentSize.height - anchor.viewportY)
                }
            }
            .modifier(GridZoomGesture(columns: viewModel.columnCount, range: LibraryViewModel.columnRange, setColumns: zoom))
            .refreshable { await viewModel.refresh() }
            .onChange(of: viewModel.scrollTarget, initial: true) { _, target in
                guard let target else { return }
                proxy.scrollTo(target, anchor: .top)
                viewModel.didReveal()
            }
        }
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 2), count: viewModel.columnCount)
    }

    private func zoom(to columns: Int, around anchor: UnitPoint) {
        if let geometry, geometry.contentSize.height > 0 {
            let viewportY = anchor.y * geometry.containerSize.height
            pinchAnchor = ((geometry.contentOffset.y + viewportY) / geometry.contentSize.height, viewportY)
        }
        viewModel.setColumns(columns)
    }

    private func header(for month: PhotoGroup) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
            if month.start == .distantPast {
                Text("Undated").font(.system(size: 15, weight: .bold))
            } else {
                Text(month.start, format: .dateTime.month(.wide)).font(.system(size: 15, weight: .bold))
                Text(month.start, format: .dateTime.year()).font(.system(size: 15, weight: .regular))
            }
        }
        .foregroundStyle(Theme.textPrimary)
        .padding(.horizontal, Theme.Spacing.md)
        .padding(.vertical, 6)
        .glassSurface(in: Capsule())
        .padding(.horizontal, Theme.Spacing.md)
        .padding(.vertical, Theme.Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var footer: some View {
        VStack(spacing: Theme.Spacing.xs) {
            if viewModel.isLoading { ProgressView().controlSize(.small) }
            Text("\(viewModel.items.count.formatted()) Photos & Videos")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Text(viewModel.serverName).font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
        }
        .padding(.top, Theme.Spacing.xl)
        .padding(.bottom, 96)
    }
}

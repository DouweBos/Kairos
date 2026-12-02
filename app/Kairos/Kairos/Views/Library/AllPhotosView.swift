// Views/Library/AllPhotosView.swift
// Kairos
//
// Every photo, newest first, under month headers that float in glass as you scroll.

import KairosKit
import SwiftUI

struct AllPhotosView: View {
    @Environment(LibraryViewModel.self) private var viewModel
    @Environment(PhotoViewerModel.self) private var viewer

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2, pinnedViews: [.sectionHeaders]) {
                    ForEach(viewModel.months) { month in
                        Section {
                            PhotoGrid(items: month.items, columns: viewModel.columnCount,
                                      thumbnailURL: { viewModel.thumbnailURL(for: $0) },
                                      open: { viewer.present($0, in: viewModel.items, client: viewModel.client) })
                        } header: {
                            header(for: month)
                        }
                        .id(month.start)
                    }
                    footer
                }
                .padding(.bottom, 80)
            }
            .modifier(GridZoomGesture(zoomIn: viewModel.zoomIn, zoomOut: viewModel.zoomOut))
            .onChange(of: viewModel.scrollTarget, initial: true) { _, target in
                guard let target else { return }
                proxy.scrollTo(target, anchor: .top)
                viewModel.didReveal()
            }
        }
    }

    private func header(for month: PhotoGroup) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
            if month.start == .distantPast {
                Text("Undated").font(.system(size: 15, weight: .bold, design: .rounded))
            } else {
                Text(month.start, format: .dateTime.month(.wide)).font(.system(size: 15, weight: .bold, design: .rounded))
                Text(month.start, format: .dateTime.year()).font(.system(size: 15, weight: .regular, design: .rounded))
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
            Text("\(viewModel.items.count.formatted()) of \(viewModel.totalCount.formatted()) Photos & Videos")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Text(viewModel.serverName).font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
        }
        .padding(.vertical, Theme.Spacing.xl)
    }
}

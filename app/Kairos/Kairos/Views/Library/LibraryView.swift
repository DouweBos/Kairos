// Views/Library/LibraryView.swift
// Kairos
//
// The selected photo library as a grid of thumbnails.

import KairosKit
import SwiftUI

struct LibraryView: View {
    @Environment(LibraryViewModel.self) private var viewModel

    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 2)]

    var body: some View {
        VStack(spacing: Theme.Spacing.md) {
            if let error = viewModel.errorMessage {
                Banner(symbol: "exclamationmark.triangle.fill", message: error, tone: .negative,
                       onDismiss: viewModel.dismissError)
            }
            grid.panel()
        }
        .padding(Theme.Spacing.lg)
        .background(Theme.background)
        .navigationTitle(viewModel.selectedLibrary?.title ?? viewModel.serverName)
        .toolbar {
            ToolbarItem {
                Menu {
                    ForEach(viewModel.libraries) { library in
                        Button(library.title) { Task { await viewModel.select(library) } }
                    }
                } label: {
                    Label("Library", systemImage: "photo.stack")
                }
                .disabled(viewModel.libraries.count < 2)
            }
            ToolbarItem {
                Button { Task { await viewModel.refresh() } } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
            }
        }
    }

    @ViewBuilder
    private var grid: some View {
        if viewModel.items.isEmpty {
            if viewModel.isLoading {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                EmptyStateView(systemImage: "photo.on.rectangle", title: "No Photos",
                               subtitle: viewModel.libraries.isEmpty ? "This server has no photo libraries." : "This library is empty.")
            }
        } else {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 2) {
                    ForEach(viewModel.items) { item in
                        PhotoTile(item: item, url: viewModel.thumbnailURL(for: item))
                            .task { await viewModel.loadMoreIfNeeded(after: item) }
                    }
                }
            }
        }
    }
}

#Preview {
    let viewModel = LibraryViewModel(client: MockPlexServerClient())
    LibraryView()
        .environment(viewModel)
        .task { await viewModel.refresh() }
}

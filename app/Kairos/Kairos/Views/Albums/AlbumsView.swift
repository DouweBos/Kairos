// Views/Albums/AlbumsView.swift
// Kairos

import KairosKit
import SwiftUI

struct AlbumsView: View {
    @Environment(AlbumsViewModel.self) private var viewModel
    @Environment(LibraryViewModel.self) private var library

    private let columns = [GridItem(.adaptive(minimum: 170, maximum: 260), spacing: Theme.Spacing.lg)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    if let error = viewModel.errorMessage {
                        Banner(symbol: "exclamationmark.triangle.fill", message: error, tone: .negative, onDismiss: viewModel.dismissError)
                    }
                    Text("My Albums").font(.cardTitle).foregroundStyle(Theme.textPrimary)
                    LazyVGrid(columns: columns, alignment: .leading, spacing: Theme.Spacing.xl) {
                        ForEach(viewModel.albums) { album in
                            NavigationLink(value: album) { AlbumCard(album: album, url: viewModel.thumbnailURL(for: album, size: 600)) }
                                .buttonStyle(PressableCardStyle())
                        }
                    }
                    if viewModel.albums.isEmpty, !viewModel.isLoading {
                        EmptyStateView(systemImage: "rectangle.stack", title: "No Albums",
                                       subtitle: "Albums you make in Plex show up here.")
                            .card()
                    }
                }
                .padding(Theme.Spacing.lg)
            }
            .background(Theme.background)
            .navigationTitle("Albums")
            .navigationDestination(for: PhotoItem.self) { AlbumDetailView(album: $0) }
        }
        .task(id: library.selectedLibrary) { await viewModel.refresh(in: library.selectedLibrary) }
    }
}

private struct AlbumCard: View {
    let album: PhotoItem
    let url: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay { RemoteImage(url: url, seed: album.id, maxPixelSize: 600) }
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                .shadow(color: Theme.viewerBackground.opacity(0.12), radius: 8, y: 4)
            Text(album.title).font(.rowTitle).foregroundStyle(Theme.textPrimary).lineLimit(1)
            if let count = album.childCount {
                Text(count, format: .number).font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
            }
        }
    }
}

struct AlbumDetailView: View {
    let album: PhotoItem
    @Environment(AlbumsViewModel.self) private var viewModel
    @Environment(PhotoViewerModel.self) private var viewer
    @Environment(LibraryViewModel.self) private var library

    var body: some View {
        let items = viewModel.contents[album.id] ?? []
        ScrollView {
            PhotoGrid(items: items, columns: library.columnCount, thumbnailURL: { viewModel.thumbnailURL(for: $0) },
                      open: { viewer.present($0, in: items, client: viewModel.client) })
        }
        .modifier(GridZoomGesture(columns: library.columnCount, range: LibraryViewModel.columnRange) { columns, _ in library.setColumns(columns) })
        .overlay { if items.isEmpty { ProgressView() } }
        .background(Theme.background)
        .navigationTitle(album.title)
        .task { await viewModel.loadContents(of: album) }
    }
}

#Preview {
    let client = MockPlexServerClient()
    let library = LibraryViewModel(client: client)
    AlbumsView()
        .environment(AlbumsViewModel(client: client))
        .environment(library)
        .environment(PhotoViewerModel())
        .task { await library.refresh() }
}

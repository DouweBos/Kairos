// Views/Collections/CollectionsView.swift
// Kairos
//
// Photos' Collections tab: pinned collections and albums in rows of rounded cards, backup status under the title.

import KairosKit
import MapKit
import SwiftUI

enum CollectionRoute: Hashable {
    case favorites, videos, map, albums
}

struct CollectionsView: View {
    @Environment(AppSession.self) private var session
    @Environment(LibraryViewModel.self) private var library
    @Environment(AlbumsViewModel.self) private var albums
    @Environment(SyncViewModel.self) private var sync

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                CollectionSection(title: "Pinned", route: nil) {
                    CollectionCard(title: "Favorites", url: cover(for: library.timeline.last(where: \.isFavorite)))
                        .navigationLink(.favorites)
                    MapCard(items: library.locatedItems).navigationLink(.map)
                    if library.hasVideos {
                        CollectionCard(title: "Videos", url: cover(for: library.items.last { $0.kind == .clip }))
                            .navigationLink(.videos)
                    }
                }
                if !albums.albums.isEmpty {
                    CollectionSection(title: "Albums", route: .albums) {
                        ForEach(albums.albums) { album in
                            NavigationLink(value: album) {
                                CollectionCard(title: album.title, url: albums.thumbnailURL(for: album, size: 600))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.vertical, Theme.Spacing.lg)
        }
        .background(Theme.background)
        .navigationTitle("Collections")
        .modifier(NavigationSubtitle(text: sync.statusLine))
        #if os(iOS)
        .toolbarTitleDisplayMode(.inlineLarge)
        #endif
        .toolbar {
            ToolbarItem {
                Button(action: session.showAccount) {
                    Label("Account", systemImage: "person.crop.circle")
                }
            }
        }
        .navigationDestination(for: CollectionRoute.self) { route in
            switch route {
            case .favorites: PhotoCollectionView(title: "Favorites", items: library.timeline.filter(\.isFavorite))
            case .videos: PhotoCollectionView(title: "Videos", items: library.items.filter { $0.kind == .clip })
            case .map: PlacesView()
            case .albums: AlbumsView()
            }
        }
        .navigationDestination(for: PhotoItem.self) { AlbumDetailView(album: $0) }
        .task(id: library.selectedLibrary) { await albums.refresh(in: library.selectedLibrary) }
        .task { await sync.refresh() }
    }

    private func cover(for item: PhotoItem?) -> URL? {
        item.flatMap { library.thumbnailURL(for: $0, size: 600) }
    }
}

/// A heading with a chevron when it opens the full list, then a row of cards that scrolls sideways.
private struct CollectionSection<Cards: View>: View {
    let title: String
    let route: CollectionRoute?
    @ViewBuilder let cards: Cards

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Group {
                if let route {
                    NavigationLink(value: route) { heading(chevron: true) }.buttonStyle(.plain)
                } else {
                    heading(chevron: false)
                }
            }
            .padding(.horizontal, Theme.Spacing.lg)
            ScrollView(.horizontal) {
                LazyHStack(spacing: Theme.Spacing.md) { cards }
                    .padding(.horizontal, Theme.Spacing.lg)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func heading(chevron: Bool) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.system(.title2, weight: .bold))
            if chevron { Image(systemName: "chevron.right").font(.system(.title3, weight: .semibold)).foregroundStyle(Theme.textSecondary) }
        }
        .foregroundStyle(Theme.textPrimary)
    }
}

/// A rounded square with its title over the photo's bottom edge, as Photos draws collections.
struct CollectionCard: View {
    let title: String
    let url: URL?
    var size: CGFloat = 160

    var body: some View {
        RemoteImage(url: url, seed: title, maxPixelSize: 600)
            .frame(width: size, height: size)
            .overlay { Theme.photoScrim }
            .overlay(alignment: .bottomLeading) {
                Text(title)
                    .font(.system(.headline))
                    .foregroundStyle(Theme.onPhoto)
                    .lineLimit(2)
                    .padding(Theme.Spacing.md)
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// The Map collection: a still map framed on where the photos were taken.
private struct MapCard: View {
    let items: [PhotoItem]

    var body: some View {
        Map(initialPosition: region.map { .region($0) } ?? .automatic, interactionModes: [])
            .mapStyle(.standard(pointsOfInterest: .excludingAll))
            .allowsHitTesting(false)
            .frame(width: 160, height: 160)
            .overlay { Theme.photoScrim }
            .overlay(alignment: .bottomLeading) {
                Text("Map").font(.system(.headline)).foregroundStyle(Theme.onPhoto).padding(Theme.Spacing.md)
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var region: MKCoordinateRegion? {
        let points = items.compactMap(\.location)
        guard let minLat = points.map(\.latitude).min(), let maxLat = points.map(\.latitude).max(),
              let minLon = points.map(\.longitude).min(), let maxLon = points.map(\.longitude).max() else { return nil }
        return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2),
                                  span: MKCoordinateSpan(latitudeDelta: max(maxLat - minLat, 0.5) * 1.4,
                                                         longitudeDelta: max(maxLon - minLon, 0.5) * 1.4))
    }
}

/// A plain grid of some of the library, for Favorites and Videos.
struct PhotoCollectionView: View {
    let title: String
    let items: [PhotoItem]
    @Environment(LibraryViewModel.self) private var library
    @Environment(PhotoViewerModel.self) private var viewer

    var body: some View {
        ScrollView {
            PhotoGrid(items: items, columns: library.columnCount, thumbnailURL: { library.thumbnailURL(for: $0) },
                      open: { viewer.present($0, in: items, client: library.client) })
        }
        .defaultScrollAnchor(.bottom)
        .overlay {
            if items.isEmpty {
                EmptyStateView(systemImage: "heart", title: "No \(title)", subtitle: "Nothing here yet.")
            }
        }
        .modifier(GridZoomGesture(columns: library.columnCount, range: LibraryViewModel.columnRange) { columns, _ in library.setColumns(columns) })
        .background(Theme.background)
        .navigationTitle(title)
    }
}

private extension View {
    func navigationLink(_ route: CollectionRoute) -> some View {
        NavigationLink(value: route) { self }.buttonStyle(.plain)
    }
}

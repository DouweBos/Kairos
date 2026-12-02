// Views/Places/PlacesView.swift
// Kairos
//
// Where the photos were taken: photo pins that merge as you zoom out, and a strip of places to fly to.

import KairosKit
import MapKit
import SwiftUI

struct PlacesView: View {
    @Environment(LibraryViewModel.self) private var library
    @Environment(PhotoViewerModel.self) private var viewer
    @State private var position: MapCameraPosition = .automatic
    @State private var cellDegrees: Double = 2

    var body: some View {
        let located = library.locatedItems
        Map(position: $position) {
            ForEach(PhotoClusters.cluster(located, cellDegrees: cellDegrees)) { cluster in
                Annotation(cluster.place ?? "", coordinate: CLLocationCoordinate2D(latitude: cluster.latitude, longitude: cluster.longitude),
                           anchor: .bottom) {
                    PhotoPin(cluster: cluster, url: cluster.items.first.flatMap { library.thumbnailURL(for: $0, size: 200) })
                        .onTapGesture { open(cluster) }
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll))
        .mapControls {
            MapCompass()
            MapScaleView()
            #if os(macOS)
            MapZoomStepper()
            #endif
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            // About a sixth of the visible span per pin keeps pins from overlapping.
            cellDegrees = max(context.region.span.longitudeDelta / 6, 0.002)
        }
        // An inset rather than an overlay, so the strip clears the tab bar while the map runs under it.
        .safeAreaInset(edge: .bottom) { placesStrip }
        .overlay {
            if located.isEmpty, !library.isLoading {
                EmptyStateView(systemImage: "map", title: "No Places",
                               subtitle: "Photos with a location show up here once your server has read their GPS data.")
                    .frame(maxWidth: 360, maxHeight: 220)
                    .card()
            }
        }
        .navigationTitle("Places")
    }

    @ViewBuilder
    private var placesStrip: some View {
        let places = PhotoClusters.places(library.locatedItems)
        if !places.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: Theme.Spacing.sm) {
                    ForEach(places) { place in
                        Button { fly(to: place) } label: {
                            HStack(spacing: Theme.Spacing.sm) {
                                RemoteImage(url: place.items.first.flatMap { library.thumbnailURL(for: $0, size: 120) },
                                            seed: place.items.first?.id ?? place.name, maxPixelSize: 120)
                                    .frame(width: 32, height: 32)
                                    .clipShape(Circle())
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(place.name).font(.system(size: 13, weight: .semibold))
                                    Text("\(place.items.count) photos").font(.system(size: 11)).foregroundStyle(Theme.textSecondary)
                                }
                            }
                            .foregroundStyle(Theme.textPrimary)
                            .padding(.leading, 4)
                            .padding(.trailing, Theme.Spacing.md)
                            .padding(.vertical, 4)
                            .glassSurface(in: Capsule())
                        }
                        .buttonStyle(PressableCardStyle())
                    }
                }
                .padding(.horizontal, Theme.Spacing.lg)
                .padding(.vertical, Theme.Spacing.sm)
            }
            .scrollIndicators(.hidden)
            .padding(.bottom, Theme.Spacing.sm)
        }
    }

    private func fly(to place: PhotoPlace) {
        withAnimation(.smooth(duration: 1.2)) {
            position = .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude),
                                                  latitudinalMeters: 12_000, longitudinalMeters: 12_000))
        }
    }

    private func open(_ cluster: PhotoCluster) {
        guard let first = cluster.items.first else { return }
        viewer.present(first, in: cluster.items, client: library.client)
    }
}

/// A photo in a white frame with a count badge, pointing at where it was taken.
private struct PhotoPin: View {
    let cluster: PhotoCluster
    let url: URL?

    var body: some View {
        VStack(spacing: 0) {
            RemoteImage(url: url, seed: cluster.items.first?.id ?? cluster.id, maxPixelSize: 200)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(3)
                .background(Theme.onPhoto, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    if cluster.items.count > 1 {
                        Text(cluster.items.count, format: .number)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.onPhoto)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Theme.accent, in: Capsule())
                            .offset(x: 8, y: -8)
                    }
                }
            Triangle()
                .fill(Theme.onPhoto)
                .frame(width: 12, height: 7)
        }
        .shadow(color: Theme.viewerBackground.opacity(0.3), radius: 6, y: 3)
        .accessibilityLabel("\(cluster.items.count) photos\(cluster.place.map { " in \($0)" } ?? "")")
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

#Preview {
    let library = LibraryViewModel(client: MockPlexServerClient())
    PlacesView()
        .environment(library)
        .environment(PhotoViewerModel())
        .task { await library.refresh() }
}

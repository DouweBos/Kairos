// PhotoClustersTests.swift
// KairosKitTests
//
// Nearby photos share a pin until the map zooms in far enough to split them.

import Foundation
import Testing
@testable import KairosKit

struct PhotoClustersTests {
    private func item(_ id: String, _ lat: Double, _ lon: Double, place: String? = nil) -> PhotoItem {
        PhotoItem(id: id, kind: .photo, title: id, thumb: nil, takenAt: nil, location: PhotoLocation(latitude: lat, longitude: lon, place: place))
    }

    @Test func nearbyPhotosShareAPinAtCoarseZoom() {
        let items = [item("a", 38.72, -9.14), item("b", 38.73, -9.15), item("c", 52.37, 4.90),
                     PhotoItem(id: "x", kind: .photo, title: "x", thumb: nil, takenAt: nil)]
        let clusters = PhotoClusters.cluster(items, cellDegrees: 1)
        #expect(clusters.map(\.items.count) == [2, 1])
        #expect(abs(clusters[0].latitude - 38.725) < 0.001)
    }

    @Test func finerCellsSplitThem() {
        let items = [item("a", 38.72, -9.14), item("b", 38.78, -9.25)]
        #expect(PhotoClusters.cluster(items, cellDegrees: 0.01).count == 2)
    }

    @Test func placesRankByCount() {
        let items = [item("a", 1, 1, place: "Lisbon"), item("b", 1, 1, place: "Tokyo"), item("c", 1, 1, place: "Tokyo")]
        #expect(PhotoClusters.places(items).map(\.name) == ["Tokyo", "Lisbon"])
    }
}

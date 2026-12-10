// Mocks/MockPlex.swift
// KairosKit
//
// In-memory plex.tv and server for previews, tests and `-KairosMockServer`.

import Foundation

public enum MockData {
    public static let server = PlexServer(
        id: "mock-server",
        name: "Living Room",
        accessToken: "mock-token",
        connections: [PlexConnection(uri: URL(string: "http://127.0.0.1:32400")!, isLocal: true, isRelay: false)],
        owned: true
    )

    public static let libraries = [PhotoLibrary(id: "1", title: "Photos"), PhotoLibrary(id: "2", title: "Camera Uploads")]

    private static let sizes = [PixelSize(width: 4032, height: 3024), PixelSize(width: 3024, height: 4032),
                                PixelSize(width: 4000, height: 4000), PixelSize(width: 1920, height: 1080)]

    private static let places: [PhotoLocation] = [
        PhotoLocation(latitude: 38.7223, longitude: -9.1393, place: "Lisbon"),
        PhotoLocation(latitude: 52.3676, longitude: 4.9041, place: "Amsterdam"),
        PhotoLocation(latitude: 46.5586, longitude: 7.8358, place: "Lauterbrunnen"),
        PhotoLocation(latitude: 35.6762, longitude: 139.6503, place: "Tokyo"),
        PhotoLocation(latitude: 40.7128, longitude: -74.0060, place: "New York"),
        PhotoLocation(latitude: 64.1466, longitude: -21.9426, place: "Reykjavík"),
    ]

    /// Four years of shots, a few days apart and in bursts, newest first like a server sorts them.
    public static let items: [PhotoItem] = {
        let now = Date(timeIntervalSince1970: 1_764_720_000)
        return (0..<360).map { index in
            let day = Double(index / 3) * 4 + Double(index % 3) * 0.02
            let size = sizes[(index * 7) % sizes.count]
            let isClip = index.isMultiple(of: 11)
            return PhotoItem(id: String(index + 1), kind: isClip ? .clip : .photo, title: "IMG_\(4000 + index)",
                             thumb: nil, takenAt: now.addingTimeInterval(-day * 86_400), pixelSize: size,
                             duration: isClip ? Double(5 + index % 40) : nil, isFavorite: index.isMultiple(of: 9),
                             location: index.isMultiple(of: 5) ? nil : location(near: places[(index / 30) % places.count], index))
        }
    }()

    private static func location(near place: PhotoLocation, _ index: Int) -> PhotoLocation {
        let jitter = Double((index * 37) % 100 - 50) / 2_000
        return PhotoLocation(latitude: place.latitude + jitter, longitude: place.longitude - jitter * 1.3, place: place.place)
    }

    public static let albums: [PhotoItem] = ["Summer in Lisbon", "Family", "Hiking", "Food", "Concerts", "Pets"]
        .enumerated().map { index, title in
            PhotoItem(id: "album-\(index)", kind: .album, title: title, thumb: nil, takenAt: items[index * 40].takenAt,
                      childCount: 12 + index * 5)
        }

    public static let localAssets: [LocalAsset] = (1...12).map { index in
        LocalAsset(id: "local-\(index)", kind: index.isMultiple(of: 4) ? .video : .photo, filename: "IMG_\(2000 + index).HEIC",
                   createdAt: Date(timeIntervalSince1970: 1_700_000_000 + Double(index) * 3_600), cloudID: "cloud-\(index)")
    }
}

public struct MockPlexAccountService: PlexAccountServiceProtocol {
    public init() {}

    public func createPin() async throws -> PlexPin { PlexPin(id: 1, code: "K41R") }
    public func authToken(for pin: PlexPin) async throws -> String? { "mock-token" }
    public func servers(token: String) async throws -> [PlexServer] { [MockData.server] }
}

public struct MockPlexServerClient: PlexServerClientProtocol {
    public let server = MockData.server
    public var libraries = MockData.libraries
    public var allItems = MockData.items
    public var allAlbums = MockData.albums

    public init() {}

    public func photoLibraries() async throws -> [PhotoLibrary] { libraries }

    public func items(in library: PhotoLibrary, start: Int, size: Int) async throws -> PhotoPage {
        let page = Array(allItems.dropFirst(start).prefix(size))
        return PhotoPage(items: page, start: start, totalSize: allItems.count)
    }

    public func recentlyAdded(in library: PhotoLibrary, count: Int) async throws -> PhotoPage {
        let newest = allItems.sorted { ($0.addedAt ?? .distantPast) > ($1.addedAt ?? .distantPast) }
        return PhotoPage(items: Array(newest.prefix(count)), start: 0, totalSize: allItems.count)
    }

    public func albums(in library: PhotoLibrary) async throws -> [PhotoItem] { allAlbums }

    public func children(of album: PhotoItem) async throws -> [PhotoItem] {
        let offset = Int(album.id.dropFirst("album-".count)) ?? 0
        return Array(allItems.dropFirst(offset * 40).prefix(album.childCount ?? 12))
    }

    public func details(of item: PhotoItem) async throws -> PhotoDetails {
        PhotoDetails(make: "Apple", model: "iPhone 14 Pro", aperture: "f/1.78", exposure: "1/89", iso: "250",
                     fileSize: 2_200_000, format: "jpeg")
    }

    public func setFavorite(_ isFavorite: Bool, for item: PhotoItem) async throws {}
    public func scan(path: String) async throws -> Bool { true }
    public func thumbnailURL(for item: PhotoItem, size: Int) -> URL? { nil }
    public func imageURL(for item: PhotoItem, maxPixelSize: Int) -> URL? { nil }
}

/// Records uploads instead of sending them.
public final class MockCameraUploadDestination: CameraUploadDestination, @unchecked Sendable {
    public let serverID = MockData.server.id
    public private(set) var uploaded: [LocalAsset] = []
    public var failingIDs: Set<String> = []
    /// Lets the mock app show a sync in progress.
    public var delay: Duration = .zero

    public init() {}

    public func upload(_ asset: LocalAsset, fileURL: URL) async throws {
        if delay > .zero { try await Task.sleep(for: delay) }
        if failingIDs.contains(asset.id) { throw KairosError.uploadFailed(filename: asset.filename) }
        uploaded.append(asset)
    }
}

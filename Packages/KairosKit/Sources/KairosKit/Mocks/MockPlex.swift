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

    public static let items: [PhotoItem] = (1...48).map { index in
        PhotoItem(id: String(index), kind: index.isMultiple(of: 7) ? .clip : .photo, title: "IMG_\(1000 + index)",
                  thumb: nil, takenAt: Date(timeIntervalSince1970: 1_700_000_000 - Double(index) * 86_400))
    }

    public static let localAssets: [LocalAsset] = (1...12).map { index in
        LocalAsset(id: "local-\(index)", kind: index.isMultiple(of: 4) ? .video : .photo, filename: "IMG_\(2000 + index).HEIC",
                   createdAt: Date(timeIntervalSince1970: 1_700_000_000 + Double(index) * 3_600))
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

    public init() {}

    public func photoLibraries() async throws -> [PhotoLibrary] { libraries }

    public func items(in library: PhotoLibrary, start: Int, size: Int) async throws -> PhotoPage {
        let page = Array(allItems.dropFirst(start).prefix(size))
        return PhotoPage(items: page, start: start, totalSize: allItems.count)
    }

    public func thumbnailURL(for item: PhotoItem, size: Int) -> URL? { nil }
}

/// Records uploads instead of sending them.
public final class MockCameraUploadDestination: CameraUploadDestination, @unchecked Sendable {
    public let serverID = MockData.server.id
    public private(set) var uploaded: [LocalAsset] = []
    public var failingIDs: Set<String> = []

    public init() {}

    public func upload(_ asset: LocalAsset, fileURL: URL) async throws {
        if failingIDs.contains(asset.id) { throw KairosError.uploadFailed(filename: asset.filename) }
        uploaded.append(asset)
    }
}

// Client/PlexServerClient.swift
// KairosKit
//
// A signed-in server: its photo libraries, their items and thumbnails.

import Foundation

public protocol PlexServerClientProtocol: Sendable {
    var server: PlexServer { get }
    func photoLibraries() async throws -> [PhotoLibrary]
    func items(in library: PhotoLibrary, start: Int, size: Int) async throws -> PhotoPage
    func thumbnailURL(for item: PhotoItem, size: Int) -> URL?
}

public struct PlexServerClient: PlexServerClientProtocol {
    public let server: PlexServer
    private let baseURL: URL
    private let client: PlexClientInfo
    private let transport: any PlexTransport

    public init(server: PlexServer, connection: PlexConnection, client: PlexClientInfo,
                transport: any PlexTransport = URLSessionTransport()) {
        self.server = server
        self.baseURL = connection.uri
        self.client = client
        self.transport = transport
    }

    /// Connects through the first connection that answers `/identity`, best first.
    public static func connect(to server: PlexServer, client: PlexClientInfo,
                               transport: any PlexTransport = URLSessionTransport()) async throws -> PlexServerClient {
        for connection in server.preferredConnections {
            let candidate = PlexServerClient(server: server, connection: connection, client: client, transport: transport)
            if (try? await candidate.get(IdentityContainer.self, path: "identity")) != nil {
                return candidate
            }
        }
        throw KairosError.noReachableConnection(server: server.name)
    }

    public func photoLibraries() async throws -> [PhotoLibrary] {
        let response = try await get(SectionsContainer.self, path: "library/sections")
        return (response.MediaContainer.Directory ?? [])
            .filter { $0.type == "photo" }
            .map { PhotoLibrary(id: $0.key, title: $0.title) }
    }

    public func items(in library: PhotoLibrary, start: Int, size: Int) async throws -> PhotoPage {
        let headers = ["X-Plex-Container-Start": String(start), "X-Plex-Container-Size": String(size)]
        let response = try await get(ItemsContainer.self, path: "library/sections/\(library.id)/all", headers: headers)
        let container = response.MediaContainer
        let items = (container.Metadata ?? []).compactMap(\.item)
        return PhotoPage(items: items, start: start, totalSize: container.totalSize ?? start + items.count)
    }

    public func thumbnailURL(for item: PhotoItem, size: Int) -> URL? {
        guard let thumb = item.thumb else { return nil }
        var components = URLComponents(url: baseURL.appending(path: "photo/:/transcode"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "url", value: thumb),
            URLQueryItem(name: "width", value: String(size)),
            URLQueryItem(name: "height", value: String(size)),
            URLQueryItem(name: "minSize", value: "1"),
            URLQueryItem(name: "format", value: "jpeg"),
            URLQueryItem(name: "X-Plex-Token", value: server.accessToken),
        ]
        return components?.url
    }

    private func get<T: Decodable>(_ type: T.Type, path: String, headers extra: [String: String] = [:]) async throws -> T {
        let headers = client.headers(token: server.accessToken).merging(extra) { $1 }
        return try await transport.json(type, url: baseURL.appending(path: path), headers: headers)
    }
}

// swiftlint:disable identifier_name
private struct IdentityContainer: Decodable {
    struct Container: Decodable { let machineIdentifier: String? }
    let MediaContainer: Container
}

private struct SectionsContainer: Decodable {
    struct Directory: Decodable {
        let key: String
        let title: String
        let type: String
    }

    struct Container: Decodable { let Directory: [Directory]? }
    let MediaContainer: Container
}

private struct ItemsContainer: Decodable {
    struct Metadata: Decodable {
        let ratingKey: String
        let type: String
        let title: String?
        let thumb: String?
        let originallyAvailableAt: String?

        var item: PhotoItem? {
            guard let kind = PhotoItem.Kind(rawValue: type == "photoalbum" ? "album" : type) else { return nil }
            return PhotoItem(id: ratingKey, kind: kind, title: title ?? "", thumb: thumb,
                             takenAt: originallyAvailableAt.flatMap(Self.dateFormatter.date(from:)))
        }

        private static let dateFormatter: DateFormatter = {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd"
            return formatter
        }()
    }

    struct Container: Decodable {
        let totalSize: Int?
        let Metadata: [Metadata]?
    }

    let MediaContainer: Container
}
// swiftlint:enable identifier_name

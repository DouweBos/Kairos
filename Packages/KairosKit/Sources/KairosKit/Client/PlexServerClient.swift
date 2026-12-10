// Client/PlexServerClient.swift
// KairosKit
//
// A signed-in server: its photo libraries, their items and thumbnails.

import Foundation

public protocol PlexServerClientProtocol: Sendable {
    var server: PlexServer { get }
    func photoLibraries() async throws -> [PhotoLibrary]
    func items(in library: PhotoLibrary, start: Int, size: Int) async throws -> PhotoPage
    /// The `count` items Plex added last, newest first; `totalSize` is the whole library.
    func recentlyAdded(in library: PhotoLibrary, count: Int) async throws -> PhotoPage
    func albums(in library: PhotoLibrary) async throws -> [PhotoItem]
    func children(of album: PhotoItem) async throws -> [PhotoItem]
    func details(of item: PhotoItem) async throws -> PhotoDetails
    /// Plex keeps favorites as a full rating.
    func setFavorite(_ isFavorite: Bool, for item: PhotoItem) async throws
    /// Asks the server to scan `path` in whichever photo library reads it; false when none does.
    func scan(path: String) async throws -> Bool
    func thumbnailURL(for item: PhotoItem, size: Int) -> URL?
    /// The full photo, sized for a screen rather than the original's megapixels.
    func imageURL(for item: PhotoItem, maxPixelSize: Int) -> URL?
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
            .map { PhotoLibrary(id: $0.key, title: $0.title, locations: ($0.Location ?? []).map(\.path)) }
    }

    public func items(in library: PhotoLibrary, start: Int, size: Int) async throws -> PhotoPage {
        try await timeline(of: library, start: start, size: size)
    }

    public func recentlyAdded(in library: PhotoLibrary, count: Int) async throws -> PhotoPage {
        try await timeline(of: library, start: 0, size: count, sort: "addedAt:desc")
    }

    private func timeline(of library: PhotoLibrary, start: Int, size: Int, sort: String? = nil) async throws -> PhotoPage {
        let headers = ["X-Plex-Container-Start": String(start), "X-Plex-Container-Size": String(size)]
        // Plex's timeline query: every photo in the section, however deep. Without clusterZoomLevel, type=13 returns
        // only photos at the top level, and no type returns only the top folders.
        var query = [URLQueryItem(name: "type", value: "13"), URLQueryItem(name: "clusterZoomLevel", value: "1"),
                     URLQueryItem(name: "includeGeolocation", value: "1")]
        if let sort { query.append(URLQueryItem(name: "sort", value: sort)) }
        let response = try await get(ItemsContainer.self, path: "library/sections/\(library.id)/all", query: query, headers: headers)
        let container = response.MediaContainer
        let items = (container.Metadata ?? []).compactMap(\.item)
        return PhotoPage(items: items, start: start, totalSize: container.totalSize ?? start + items.count)
    }

    public func albums(in library: PhotoLibrary) async throws -> [PhotoItem] {
        // type=14 is Plex's photo album; sections otherwise list loose photos and albums mixed.
        let response = try await get(ItemsContainer.self, path: "library/sections/\(library.id)/all",
                                     query: [URLQueryItem(name: "type", value: "14")])
        return (response.MediaContainer.Metadata ?? []).compactMap(\.item).filter { $0.kind == .album }
    }

    public func children(of album: PhotoItem) async throws -> [PhotoItem] {
        let response = try await get(ItemsContainer.self, path: "library/metadata/\(album.id)/children",
                                     query: [URLQueryItem(name: "includeGeolocation", value: "1")])
        return (response.MediaContainer.Metadata ?? []).compactMap(\.item)
    }

    public func details(of item: PhotoItem) async throws -> PhotoDetails {
        let response = try await get(ItemsContainer.self, path: "library/metadata/\(item.id)")
        return response.MediaContainer.Metadata?.first?.details ?? PhotoDetails()
    }

    public func setFavorite(_ isFavorite: Bool, for item: PhotoItem) async throws {
        var request = URLRequest(url: baseURL.appending(path: ":/rate").appending(queryItems: [
            URLQueryItem(name: "key", value: item.id),
            URLQueryItem(name: "identifier", value: "com.plexapp.plugins.library"),
            URLQueryItem(name: "rating", value: isFavorite ? "10" : "-1"),
        ]))
        request.httpMethod = "PUT"
        client.headers(token: server.accessToken).forEach { request.setValue($1, forHTTPHeaderField: $0) }
        let (_, response) = try await transport.data(for: request)
        guard (200..<300).contains(response.statusCode) else { throw KairosError.http(status: response.statusCode) }
    }

    public func scan(path: String) async throws -> Bool {
        let folder = path.hasSuffix("/") ? path : path + "/"
        guard let library = try await photoLibraries().first(where: { library in
            library.locations.contains { folder.hasPrefix($0.hasSuffix("/") ? $0 : $0 + "/") }
        }) else { return false }
        var request = URLRequest(url: baseURL.appending(path: "library/sections/\(library.id)/refresh")
            .appending(queryItems: [URLQueryItem(name: "path", value: path)]))
        client.headers(token: server.accessToken).forEach { request.setValue($1, forHTTPHeaderField: $0) }
        let (_, response) = try await transport.data(for: request)
        guard (200..<300).contains(response.statusCode) else { throw KairosError.http(status: response.statusCode) }
        return true
    }

    public func thumbnailURL(for item: PhotoItem, size: Int) -> URL? {
        transcodeURL(path: item.thumb, width: size, height: size)
    }

    public func imageURL(for item: PhotoItem, maxPixelSize: Int) -> URL? {
        transcodeURL(path: item.original ?? item.thumb, width: maxPixelSize, height: maxPixelSize)
    }

    private func transcodeURL(path: String?, width: Int, height: Int) -> URL? {
        guard let path else { return nil }
        var components = URLComponents(url: baseURL.appending(path: "photo/:/transcode"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "url", value: path),
            URLQueryItem(name: "width", value: String(width)),
            URLQueryItem(name: "height", value: String(height)),
            URLQueryItem(name: "minSize", value: "1"),
            URLQueryItem(name: "format", value: "jpeg"),
            URLQueryItem(name: "X-Plex-Token", value: server.accessToken),
        ]
        return components?.url
    }

    private func get<T: Decodable>(_ type: T.Type, path: String, query: [URLQueryItem] = [],
                                   headers extra: [String: String] = [:]) async throws -> T {
        let headers = client.headers(token: server.accessToken).merging(extra) { $1 }
        let url = query.isEmpty ? baseURL.appending(path: path) : baseURL.appending(path: path).appending(queryItems: query)
        return try await transport.json(type, url: url, headers: headers)
    }
}

// swiftlint:disable identifier_name
private struct IdentityContainer: Decodable {
    struct Container: Decodable { let machineIdentifier: String? }
    let MediaContainer: Container
}

private struct SectionsContainer: Decodable {
    struct Directory: Decodable {
        struct Location: Decodable { let path: String }
        let key: String
        let title: String
        let type: String
        let Location: [Location]?
    }

    struct Container: Decodable { let Directory: [Directory]? }
    let MediaContainer: Container
}

struct ItemsContainer: Decodable {
    struct Media: Decodable {
        struct Part: Decodable {
            let key: String?
            let orientation: Int?
            let size: Int64?
            let container: String?
        }
        let width: Int?
        let height: Int?
        let make: String?
        let model: String?
        let lens: String?
        let aperture: String?
        let exposure: String?
        let iso: String?
        let container: String?
        let Part: [Part]?
    }

    struct GeolocationElement: Decodable {
        struct Point: Decodable {
            let latitude: Double
            let longitude: Double
        }

        struct Tag: Decodable { let tag: String }
        let Coordinates: OneOrMany<Point>?
        let Place: OneOrMany<Tag>?

        var location: PhotoLocation? {
            Coordinates?.first.map { PhotoLocation(latitude: $0.latitude, longitude: $0.longitude, place: Place?.first?.tag) }
        }
    }

    struct Metadata: Decodable {
        let ratingKey: String
        let type: String
        let title: String?
        let thumb: String?
        let originallyAvailableAt: String?
        let addedAt: Double?
        let duration: Int?
        let userRating: Double?
        let leafCount: Int?
        let childCount: Int?
        let Media: [Media]?
        let Geolocation: OneOrMany<GeolocationElement>?

        var item: PhotoItem? {
            guard let kind = PhotoItem.Kind(rawValue: type == "photoalbum" ? "album" : type) else { return nil }
            let media = Media?.first
            let part = media?.Part?.first
            // Plex gives the stored pixels; EXIF orientations 5–8 turn them a quarter, as the transcoder does.
            let turned = (5...8).contains(part?.orientation ?? 1)
            let size = media.flatMap { media in
                media.width.flatMap { width in
                    media.height.map { turned ? PixelSize(width: $0, height: width) : PixelSize(width: width, height: $0) }
                }
            }
            let taken = Self.takenAt(day: originallyAvailableAt, partKey: part?.key)
            return PhotoItem(id: ratingKey, kind: kind, title: title ?? "", thumb: thumb,
                             original: kind == .photo ? part?.key : nil,
                             takenAt: taken?.date,
                             pixelSize: size, duration: duration.map { TimeInterval($0) / 1000 },
                             // Plex rates out of 10; the photo apps treat a full rating as a favorite.
                             isFavorite: (userRating ?? 0) >= 10, childCount: leafCount ?? childCount,
                             location: Geolocation?.first?.location, addedAt: addedAt.map(Date.init(timeIntervalSince1970:)),
                             takenAtHasTime: taken?.hasTime ?? false)
        }

        var details: PhotoDetails {
            let media = Media?.first
            let part = media?.Part?.first
            return PhotoDetails(make: media?.make, model: media?.model, lens: media?.lens, aperture: media?.aperture,
                                exposure: media?.exposure, iso: media?.iso, fileSize: part?.size,
                                format: part?.container ?? media?.container)
        }

        /// Plex only keeps the capture day. Part keys embed the file's modification time
        /// (`/library/parts/<id>/<mtime>/file.jpg`), which Kairos sets to the capture time, so it's used when it falls on that day.
        static func takenAt(day: String?, partKey: String?) -> (date: Date, hasTime: Bool)? {
            guard let day, let date = dateFormatter.date(from: day) else { return nil }
            let components = partKey?.split(separator: "/") ?? []
            if components.count >= 4, components[1] == "parts", let seconds = TimeInterval(components[3]) {
                let modified = Date(timeIntervalSince1970: seconds)
                if dateFormatter.string(from: modified) == day { return (modified, true) }
            }
            return (date, false)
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

/// PMS writes some child elements as a single object and others as an array.
struct OneOrMany<Element: Decodable>: Decodable {
    let values: [Element]

    var first: Element? { values.first }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let values = try? container.decode([Element].self) {
            self.values = values
        } else {
            values = [try container.decode(Element.self)]
        }
    }
}


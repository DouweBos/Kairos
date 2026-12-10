// PlexClientTests.swift
// KairosKitTests
//
// The Plex clients send the X-Plex headers and read plex.tv and server JSON into Kairos's models.

import Foundation
import Testing
@testable import KairosKit

private final class StubTransport: PlexTransport, @unchecked Sendable {
    var responses: [String: (Int, String)] = [:]
    private(set) var requests: [URLRequest] = []

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        let path = request.url?.path ?? ""
        let (status, body) = responses[path] ?? (404, "")
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (Data(body.utf8), response)
    }
}

struct PlexClientTests {
    private let info = PlexClientInfo(product: "Kairos", version: "0.1.0", platform: "macOS", deviceName: "Test", clientIdentifier: "abc")

    @Test func pinSignInSendsClientHeadersAndReadsTheToken() async throws {
        let transport = StubTransport()
        transport.responses["/api/v2/pins"] = (201, #"{"id": 7, "code": "WXYZ"}"#)
        transport.responses["/api/v2/pins/7"] = (200, #"{"id": 7, "code": "WXYZ", "authToken": "token"}"#)
        let service = PlexAccountService(client: info, transport: transport)

        let pin = try await service.createPin()
        #expect(pin == PlexPin(id: 7, code: "WXYZ"))
        #expect(try await service.authToken(for: pin) == "token")
        #expect(transport.requests.first?.value(forHTTPHeaderField: "X-Plex-Client-Identifier") == "abc")
        #expect(transport.requests.first?.httpMethod == "POST")
    }

    @Test func expiredPinThrows() async {
        let service = PlexAccountService(client: info, transport: StubTransport())
        await #expect(throws: KairosError.pinExpired) {
            _ = try await service.authToken(for: PlexPin(id: 9, code: "GONE"))
        }
    }

    @Test func resourcesKeepOnlyServersAndRankConnections() async throws {
        let transport = StubTransport()
        transport.responses["/api/v2/resources"] = (200, """
        [{"name": "Den", "product": "Plex Media Server", "clientIdentifier": "s1", "accessToken": "t", "owned": true,
          "connections": [{"uri": "https://relay.example", "local": false, "relay": true},
                          {"uri": "http://10.0.0.2:32400", "local": true, "relay": false}]},
         {"name": "Phone", "product": "Plex for iOS", "clientIdentifier": "p1", "connections": []}]
        """)
        let servers = try await PlexAccountService(client: info, transport: transport).servers(token: "t")
        #expect(servers.map(\.name) == ["Den"])
        #expect(servers[0].preferredConnections.first?.isLocal == true)
    }

    @Test func photoSectionsAndPagedItemsAreRead() async throws {
        let transport = StubTransport()
        transport.responses["/library/sections"] = (200, """
        {"MediaContainer": {"Directory": [{"key": "3", "title": "Photos", "type": "photo"},
                                          {"key": "4", "title": "Movies", "type": "movie"}]}}
        """)
        transport.responses["/library/sections/3/all"] = (200, """
        {"MediaContainer": {"totalSize": 3, "Metadata": [
          {"ratingKey": "10", "type": "photo", "title": "Beach", "thumb": "/library/metadata/10/thumb/1",
           "originallyAvailableAt": "2024-07-01", "userRating": 10,
           "Media": [{"width": 4032, "height": 3024, "Part": [{"key": "/library/parts/10/file.jpg"}]}],
           "Geolocation": [{"Coordinates": {"latitude": 38.72, "longitude": -9.14}, "Place": [{"tag": "Lisbon"}]}]},
          {"ratingKey": "11", "type": "photoalbum", "title": "Trip"}]}}
        """)
        let client = PlexServerClient(server: MockData.server, connection: MockData.server.connections[0], client: info,
                                      transport: transport)

        let libraries = try await client.photoLibraries()
        #expect(libraries == [PhotoLibrary(id: "3", title: "Photos")])
        let page = try await client.items(in: libraries[0], start: 0, size: 2)
        #expect(page.items.map(\.kind) == [.photo, .album])
        #expect(page.hasMore)
        #expect(page.items[0].location == PhotoLocation(latitude: 38.72, longitude: -9.14, place: "Lisbon"))
        #expect(page.items[0].isFavorite)
        #expect(page.items[0].aspectRatio > 1)
        #expect(page.items[0].original == "/library/parts/10/file.jpg")
        #expect(transport.requests.last?.value(forHTTPHeaderField: "X-Plex-Container-Size") == "2")
        #expect(client.thumbnailURL(for: page.items[0], size: 300)?.path == "/photo/:/transcode")

        _ = try await client.recentlyAdded(in: libraries[0], count: 50)
        #expect(transport.requests.last?.url?.query?.contains("sort=addedAt:desc") == true)
        #expect(transport.requests.last?.value(forHTTPHeaderField: "X-Plex-Container-Start") == "0")
    }

    @Test func scanTargetsTheLibraryThatReadsThePath() async throws {
        let transport = StubTransport()
        transport.responses["/library/sections"] = (200, """
        {"MediaContainer": {"Directory": [{"key": "3", "title": "Photos", "type": "photo", "Location": [{"path": "/data/photos"}]}]}}
        """)
        transport.responses["/library/sections/3/refresh"] = (200, "")
        let client = PlexServerClient(server: MockData.server, connection: MockData.server.connections[0], client: info,
                                      transport: transport)
        #expect(try await client.scan(path: "/data/photos/Kairos"))
        #expect(transport.requests.last?.url?.query == "path=/data/photos/Kairos")
        #expect(try await client.scan(path: "/data/photography") == false)
    }

    @Test func detailsAndFavoritesTalkToTheItem() async throws {
        let transport = StubTransport()
        transport.responses["/library/metadata/7"] = (200, """
        {"MediaContainer": {"Metadata": [{"ratingKey": "7", "type": "photo", "Media": [{"aperture": "f/2.6", "exposure": "1/62",
          "iso": "50", "make": "SAMSUNG", "model": "GT-I9195", "container": "jpeg",
          "Part": [{"key": "/library/parts/7/0/file.jpg", "size": 2057420, "container": "jpeg"}]}]}]}}
        """)
        transport.responses["/:/rate"] = (200, "")
        let client = PlexServerClient(server: MockData.server, connection: MockData.server.connections[0], client: info,
                                      transport: transport)
        let item = PhotoItem(id: "7", kind: .photo, title: "", thumb: nil, takenAt: nil)
        let details = try await client.details(of: item)
        #expect(details.camera == "Samsung GT-I9195")
        #expect(details.iso == "50" && details.fileSize == 2_057_420)

        try await client.setFavorite(true, for: item)
        #expect(transport.requests.last?.httpMethod == "PUT")
        #expect(transport.requests.last?.url?.query?.contains("rating=10") == true)
    }

    @Test func captureTimeComesFromThePartWhenItMatchesTheDay() throws {
        let modified = try #require(Calendar.current.date(from: DateComponents(year: 2015, month: 9, day: 23, hour: 23, minute: 34)))
        let key = "/library/parts/83146/\(Int(modified.timeIntervalSince1970))/file.jpg"
        let timed = try #require(ItemsContainer.Metadata.takenAt(day: "2015-09-23", partKey: key))
        #expect(timed.hasTime && timed.date == modified)
        let dayOnly = try #require(ItemsContainer.Metadata.takenAt(day: "2015-09-22", partKey: key))
        #expect(!dayOnly.hasTime)
    }

    @Test func quarterTurnedPhotosSwapTheirSize() async throws {
        let transport = StubTransport()
        transport.responses["/library/sections/3/all"] = (200, """
        {"MediaContainer": {"Metadata": [{"ratingKey": "1", "type": "photo", "originallyAvailableAt": "2015-07-31",
          "Media": [{"width": 3264, "height": 2448, "Part": [{"key": "/library/parts/1/0/file.jpg", "orientation": 6}]}]}]}}
        """)
        let client = PlexServerClient(server: MockData.server, connection: MockData.server.connections[0], client: info,
                                      transport: transport)
        let item = try #require(try await client.items(in: PhotoLibrary(id: "3", title: "Photos"), start: 0, size: 1).items.first)
        #expect(item.pixelSize == PixelSize(width: 2448, height: 3264))
        #expect(!item.takenAtHasTime)
    }
}

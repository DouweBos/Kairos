// Client/PlexAccountService.swift
// KairosKit
//
// plex.tv: PIN sign-in and the servers the account can reach.

import Foundation

public struct PlexPin: Sendable, Equatable {
    public let id: Int
    public let code: String
}

public protocol PlexAccountServiceProtocol: Sendable {
    func createPin() async throws -> PlexPin
    /// The token once the user has claimed the PIN at plex.tv/link, nil while still waiting.
    func authToken(for pin: PlexPin) async throws -> String?
    func servers(token: String) async throws -> [PlexServer]
}

public struct PlexAccountService: PlexAccountServiceProtocol {
    static let baseURL = URL(string: "https://clients.plex.tv")!
    public static let linkURL = URL(string: "https://plex.tv/link")!

    private let client: PlexClientInfo
    private let transport: any PlexTransport

    public init(client: PlexClientInfo, transport: any PlexTransport = URLSessionTransport()) {
        self.client = client
        self.transport = transport
    }

    public func createPin() async throws -> PlexPin {
        let url = Self.baseURL.appending(path: "api/v2/pins")
        let pin = try await transport.json(PinResponse.self, url: url, method: "POST", headers: client.headers(token: nil))
        return PlexPin(id: pin.id, code: pin.code)
    }

    public func authToken(for pin: PlexPin) async throws -> String? {
        let url = Self.baseURL.appending(path: "api/v2/pins/\(pin.id)")
        do {
            let response = try await transport.json(PinResponse.self, url: url, headers: client.headers(token: nil))
            return response.authToken.flatMap { $0.isEmpty ? nil : $0 }
        } catch KairosError.http(status: 404) {
            throw KairosError.pinExpired
        }
    }

    public func servers(token: String) async throws -> [PlexServer] {
        var components = URLComponents(url: Self.baseURL.appending(path: "api/v2/resources"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "includeHttps", value: "1"), URLQueryItem(name: "includeRelay", value: "1")]
        let resources = try await transport.json([ResourceResponse].self, url: components.url!, headers: client.headers(token: token))
        return resources.filter { $0.product == "Plex Media Server" }.map(\.server)
    }
}

private struct PinResponse: Decodable {
    let id: Int
    let code: String
    let authToken: String?
}

private struct ResourceResponse: Decodable {
    struct Connection: Decodable {
        let uri: String
        let local: Bool
        let relay: Bool
    }

    let name: String
    let product: String
    let clientIdentifier: String
    let accessToken: String?
    let owned: Bool?
    let connections: [Connection]

    var server: PlexServer {
        PlexServer(
            id: clientIdentifier,
            name: name,
            accessToken: accessToken,
            connections: connections.compactMap { connection in
                URL(string: connection.uri).map { PlexConnection(uri: $0, isLocal: connection.local, isRelay: connection.relay) }
            },
            owned: owned ?? false
        )
    }
}

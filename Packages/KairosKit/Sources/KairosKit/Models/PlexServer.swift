// Models/PlexServer.swift
// KairosKit

import Foundation

/// A Plex Media Server the account can reach, as plex.tv lists it.
public struct PlexServer: Sendable, Hashable, Identifiable, Codable {
    public let id: String
    public let name: String
    public let accessToken: String?
    public let connections: [PlexConnection]
    public let owned: Bool

    public init(id: String, name: String, accessToken: String?, connections: [PlexConnection], owned: Bool) {
        self.id = id
        self.name = name
        self.accessToken = accessToken
        self.connections = connections
        self.owned = owned
    }

    /// Local before remote before relay, HTTPS first within each.
    public var preferredConnections: [PlexConnection] {
        connections.sorted { $0.rank < $1.rank }
    }
}

public struct PlexConnection: Sendable, Hashable, Codable {
    public let uri: URL
    public let isLocal: Bool
    public let isRelay: Bool

    public init(uri: URL, isLocal: Bool, isRelay: Bool) {
        self.uri = uri
        self.isLocal = isLocal
        self.isRelay = isRelay
    }

    var rank: Int {
        (isRelay ? 4 : isLocal ? 0 : 2) + (uri.scheme == "https" ? 0 : 1)
    }
}

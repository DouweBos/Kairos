// Client/PlexClientInfo.swift
// KairosKit

import Foundation

/// Who is calling: sent as the X-Plex-* headers on every request.
public struct PlexClientInfo: Sendable, Hashable {
    public let product: String
    public let version: String
    public let platform: String
    public let deviceName: String
    /// Stable per install; plex.tv ties the token and device to it.
    public let clientIdentifier: String

    public init(product: String, version: String, platform: String, deviceName: String, clientIdentifier: String) {
        self.product = product
        self.version = version
        self.platform = platform
        self.deviceName = deviceName
        self.clientIdentifier = clientIdentifier
    }

    public func headers(token: String?) -> [String: String] {
        var headers = [
            "Accept": "application/json",
            "X-Plex-Product": product,
            "X-Plex-Version": version,
            "X-Plex-Platform": platform,
            "X-Plex-Device-Name": deviceName,
            "X-Plex-Client-Identifier": clientIdentifier,
        ]
        headers["X-Plex-Token"] = token
        return headers
    }
}

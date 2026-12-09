// TokenValidator.swift
// KairosHelper
//
// Uploaders prove themselves with the Plex token they already have; the helper keeps no credentials of its own.

import AsyncHTTPClient
import Foundation
import NIOCore

public enum TokenVerdict: Sendable, Equatable {
    case allowed
    case rejected
    case noPhotoLibrary
    case plexUnreachable
}

public protocol TokenValidating: Sendable {
    func verdict(for token: String) async -> TokenVerdict
}

/// Allows a token that can list this server's libraries and sees at least one photo library.
public actor PlexTokenValidator: TokenValidating {
    private let plexURL: URL
    private let client: HTTPClient
    private var cache: [String: Date] = [:]
    private let lifetime: TimeInterval = 600

    public init(plexURL: URL, client: HTTPClient = .shared) {
        self.plexURL = plexURL
        self.client = client
    }

    public func verdict(for token: String) async -> TokenVerdict {
        if let expiry = cache[token], expiry > .now { return .allowed }
        var request = HTTPClientRequest(url: plexURL.appending(path: "library/sections").absoluteString)
        request.headers.add(name: "X-Plex-Token", value: token)
        request.headers.add(name: "Accept", value: "application/json")
        let body: ByteBuffer
        do {
            let response = try await client.execute(request, timeout: .seconds(10))
            guard response.status == .ok else { return .rejected }
            body = try await response.body.collect(upTo: 4 << 20)
        } catch {
            return .plexUnreachable
        }
        guard let sections = try? JSONDecoder().decode(Sections.self, from: Data(buffer: body)) else { return .rejected }
        guard sections.MediaContainer.Directory?.contains(where: { $0.type == "photo" }) == true else { return .noPhotoLibrary }
        cache[token] = .now.addingTimeInterval(lifetime)
        return .allowed
    }

    // swiftlint:disable:next identifier_name
    private struct Sections: Decodable {
        struct Directory: Decodable { let type: String }
        struct Container: Decodable { let Directory: [Directory]? } // swiftlint:disable:this identifier_name
        let MediaContainer: Container // swiftlint:disable:this identifier_name
    }
}

// Client/PlexTransport.swift
// KairosKit
//
// The one place requests go out, so tests can stub the network.

import Foundation

public protocol PlexTransport: Sendable {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

public nonisolated struct URLSessionTransport: PlexTransport {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw KairosError.invalidResponse }
        return (data, http)
    }
}

extension PlexTransport {
    func json<T: Decodable>(_ type: T.Type, url: URL, method: String = "GET", headers: [String: String]) async throws -> T {
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = method
        headers.forEach { request.setValue($1, forHTTPHeaderField: $0) }
        let (data, response) = try await data(for: request)
        guard (200..<300).contains(response.statusCode) else { throw KairosError.http(status: response.statusCode) }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw KairosError.invalidResponse
        }
    }
}

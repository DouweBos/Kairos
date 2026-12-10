// Sync/KairosHelperDestination.swift
// KairosKit
//
// Uploads to the Kairos Helper container in resumable chunks, then has Plex scan the folder it writes to.

import CryptoKit
import Foundation

public struct KairosHelperInfo: Sendable, Decodable, Equatable {
    public let version: String
    public let plexPath: String?
    public let pathTemplate: String
}

public struct KairosHelperDestination: CameraUploadDestination {
    public let baseURL: URL
    public let serverID: String
    private let token: String
    private let deviceName: String
    private let transport: any PlexTransport
    private let server: (any PlexServerClientProtocol)?
    private let info: KairosHelperInfo
    private let chunkSize: Int

    /// Checks the helper answers and accepts this token before anything is uploaded.
    public static func connect(to baseURL: URL, token: String, deviceName: String, server: any PlexServerClientProtocol,
                               transport: any PlexTransport = URLSessionTransport()) async throws -> KairosHelperDestination {
        var request = URLRequest(url: baseURL.appending(path: "v1/info"), timeoutInterval: 15)
        request.setValue(token, forHTTPHeaderField: "X-Plex-Token")
        let (data, response) = try await transport.data(for: request)
        guard (200..<300).contains(response.statusCode) else {
            if let refusal = try? JSONDecoder().decode(HelperRefusal.self, from: data) {
                throw KairosError.helperRefused(message: refusal.error)
            }
            throw KairosError.http(status: response.statusCode)
        }
        guard let info = try? JSONDecoder().decode(KairosHelperInfo.self, from: data) else { throw KairosError.invalidResponse }
        return KairosHelperDestination(baseURL: baseURL, serverID: server.server.id, token: token, deviceName: deviceName,
                                       transport: transport, server: server, info: info)
    }

    init(baseURL: URL, serverID: String, token: String, deviceName: String, transport: any PlexTransport,
         server: (any PlexServerClientProtocol)?, info: KairosHelperInfo, chunkSize: Int = 8 << 20) {
        self.baseURL = baseURL
        self.serverID = serverID
        self.token = token
        self.deviceName = deviceName
        self.transport = transport
        self.server = server
        self.info = info
        self.chunkSize = chunkSize
    }

    /// The same photo hashes to the same key on every device, so the helper stores it once.
    public static func key(for asset: LocalAsset) -> String {
        let digest = SHA256.hash(data: Data((asset.cloudID ?? asset.id).utf8))
        return digest.prefix(20).map { String(format: "%02x", $0) }.joined()
    }

    public func upload(_ asset: LocalAsset, fileURL: URL) async throws {
        let key = Self.key(for: asset)
        let state = try await transport.json(AssetState.self, url: assetURL(key), headers: headers)
        if state.state == "complete" { return }

        let length = Int64(try fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0)
        var offset = state.offset
        while offset < length {
            try Task.checkCancellation()
            let chunk = try await Self.readChunk(of: fileURL, at: offset, count: chunkSize)
            let response = try await put(chunk, key: key, offset: offset, length: length, asset: asset, filename: fileURL.lastPathComponent)
            if response.state == "complete" { return }
            offset = response.offset
        }
    }

    public func finishBatch() async {
        guard let plexPath = info.plexPath, let server else { return }
        _ = try? await server.scan(path: plexPath)
    }

    @concurrent private nonisolated static func readChunk(of url: URL, at offset: Int64, count: Int) async throws -> Data {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        try handle.seek(toOffset: UInt64(offset))
        return try handle.read(upToCount: count) ?? Data()
    }

    private struct HelperRefusal: Decodable { let error: String }

    private var headers: [String: String] { ["X-Plex-Token": token, "Accept": "application/json"] }

    private func assetURL(_ key: String) -> URL { baseURL.appending(path: "v1/assets/\(key)") }

    private func put(_ chunk: Data, key: String, offset: Int64, length: Int64, asset: LocalAsset, filename: String) async throws -> AssetState {
        let created = (asset.createdAt ?? .now).timeIntervalSince1970
        var request = URLRequest(url: assetURL(key).appending(queryItems: [
            URLQueryItem(name: "filename", value: filename),
            URLQueryItem(name: "createdAt", value: String(Int(created))),
            URLQueryItem(name: "device", value: deviceName),
        ]), timeoutInterval: 120)
        request.httpMethod = "PUT"
        request.httpBody = chunk
        headers.forEach { request.setValue($1, forHTTPHeaderField: $0) }
        request.setValue(String(offset), forHTTPHeaderField: "Upload-Offset")
        request.setValue(String(length), forHTTPHeaderField: "Upload-Length")
        let (data, response) = try await transport.data(for: request)
        switch response.statusCode {
        case 200, 202, 409:
            // 409 carries the offset the helper already has; carry on from there.
            guard let state = try? JSONDecoder().decode(AssetState.self, from: data) else { throw KairosError.invalidResponse }
            return state
        default:
            throw KairosError.uploadFailed(filename: filename)
        }
    }

    private struct AssetState: Decodable {
        let state: String
        let offset: Int64

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            state = try container.decodeIfPresent(String.self, forKey: .state) ?? "partial"
            offset = try container.decodeIfPresent(Int64.self, forKey: .offset) ?? 0
        }

        private enum CodingKeys: String, CodingKey { case state, offset }
    }
}

// HelperTests.swift
// KairosHelperCoreTests
//
// Uploads resume by offset, land under the template without overwriting, and are stored once per key.

import Foundation
import HTTPTypes
import Hummingbird
import HummingbirdTesting
import Testing
@testable import KairosHelperCore

private struct StubValidator: TokenValidating {
    func verdict(for token: String) async -> TokenVerdict {
        switch token {
        case "good": .allowed
        case "no-photos": .noPhotoLibrary
        default: .rejected
        }
    }
}

private func makeConfiguration() throws -> HelperConfiguration {
    let root = FileManager.default.temporaryDirectory.appending(path: "kairos-helper-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    return HelperConfiguration(uploadRoot: root, plexURL: URL(string: "http://127.0.0.1:32400")!, plexPath: "/data/photos/Kairos",
                               minFreeBytes: 0)
}

private let july = Date(timeIntervalSince1970: 1_720_000_000) // 3 July 2024

struct AssetStoreTests {
    @Test func resumesAndFilesUnderTheTemplate() async throws {
        let configuration = try makeConfiguration()
        let store = AssetStore(configuration: configuration)
        let key = "abcdef0123456789abcdef"
        let metadata = AssetMetadata(filename: "IMG_0001.HEIC", createdAt: july, device: "Douwe's iPhone")

        let first = try await store.append(Data("hello ".utf8), to: key, offset: 0, length: 11, metadata: metadata)
        #expect(first == AssetState(state: .partial, offset: 6, path: nil))
        await #expect(throws: StoreError.offsetMismatch(expected: 6)) {
            _ = try await store.append(Data("x".utf8), to: key, offset: 0, length: 11, metadata: metadata)
        }
        let done = try await store.append(Data("world".utf8), to: key, offset: 6, length: 11, metadata: metadata)
        let path = try #require(done.path)
        #expect(path.hasSuffix("/2024/2024-07/IMG_0001.HEIC"))
        #expect(try String(contentsOf: configuration.uploadRoot.appending(path: path), encoding: .utf8) == "hello world")
    }

    @Test func sameKeyIsStoredOnceAndNamesNeverCollide() async throws {
        let store = AssetStore(configuration: try makeConfiguration())
        let metadata = AssetMetadata(filename: "IMG_0001.HEIC", createdAt: july, device: "iPhone")
        let one = try await store.append(Data("a".utf8), to: "key-one-0123456789", offset: 0, length: 1, metadata: metadata)
        let again = try await store.append(Data("a".utf8), to: "key-one-0123456789", offset: 0, length: 1, metadata: metadata)
        let other = try await store.append(Data("b".utf8), to: "key-two-0123456789", offset: 0, length: 1, metadata: metadata)
        #expect(again.path == one.path)
        #expect(other.path?.hasSuffix("IMG_0001 (2).HEIC") == true)
    }

    @Test func namesCannotEscapeTheRoot() {
        let metadata = AssetMetadata(filename: "../../etc/passwd", createdAt: july, device: "../..")
        #expect(!AssetStore.render("{device}/{year}", metadata: metadata).contains(".."))
        #expect(AssetStore.sanitize("../../etc/passwd", fallback: "x") == "passwd")
        #expect(AssetStore.sanitize(".hidden", fallback: "x") == "hidden")
        #expect(!AssetStore.isValid("../short"))
    }
}

struct HelperAPITests {
    @Test func rejectsUnknownTokens() async throws {
        let app = buildApplication(configuration: try makeConfiguration(), validator: StubValidator())
        try await app.test(.router) { client in
            try await client.execute(uri: "/health", method: .get) { #expect($0.status == .ok) }
            try await client.execute(uri: "/v1/info", method: .get, headers: [.plexToken: "bad"]) { #expect($0.status == .unauthorized) }
        }
    }

    @Test func explainsAMissingPhotoLibrary() async throws {
        let app = buildApplication(configuration: try makeConfiguration(), validator: StubValidator())
        try await app.test(.router) { client in
            try await client.execute(uri: "/v1/info", method: .get, headers: [.plexToken: "no-photos"]) { response in
                #expect(response.status == .forbidden)
                #expect(String(buffer: response.body).contains("no Photos library"))
            }
        }
    }

    @Test func uploadsInChunksAndReportsState() async throws {
        let app = buildApplication(configuration: try makeConfiguration(), validator: StubValidator())
        let key = "0123456789abcdef0123"
        let query = "filename=IMG_7.JPG&createdAt=\(Int(july.timeIntervalSince1970))&device=iPad"
        try await app.test(.router) { client in
            try await client.execute(uri: "/v1/info", method: .get, headers: [.plexToken: "good"]) { response in
                #expect(String(buffer: response.body).contains("/data/photos/Kairos"))
            }
            try await client.execute(uri: "/v1/assets/\(key)?\(query)", method: .put,
                                     headers: [.plexToken: "good", .uploadOffset: "0", .uploadLength: "4"],
                                     body: ByteBuffer(string: "ab")) { #expect($0.status == .accepted) }
            try await client.execute(uri: "/v1/assets/\(key)", method: .get, headers: [.plexToken: "good"]) { response in
                #expect(String(buffer: response.body).contains(#""offset":2"#))
            }
            try await client.execute(uri: "/v1/assets/\(key)?\(query)", method: .put,
                                     headers: [.plexToken: "good", .uploadOffset: "0", .uploadLength: "4"],
                                     body: ByteBuffer(string: "ab")) { #expect($0.status == .conflict) }
            try await client.execute(uri: "/v1/assets/\(key)?\(query)", method: .put,
                                     headers: [.plexToken: "good", .uploadOffset: "2", .uploadLength: "4"],
                                     body: ByteBuffer(string: "cd")) { response in
                #expect(response.status == .ok)
                #expect(String(buffer: response.body).contains("iPad"))
            }
        }
    }
}

// KairosHelperDestinationTests.swift
// KairosKitTests
//
// The helper client resumes from the helper's offset, sends chunks in order and keys a photo by its iCloud identity.

import Foundation
import Testing
@testable import KairosKit

private final class HelperStub: PlexTransport, @unchecked Sendable {
    var stored = Data()
    var complete = false
    var puts: [(offset: String?, size: Int)] = []

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let url = request.url!
        func reply(_ status: Int, _ body: String) -> (Data, HTTPURLResponse) {
            (Data(body.utf8), HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!)
        }
        if request.httpMethod == "PUT" {
            let offset = request.value(forHTTPHeaderField: "Upload-Offset")
            let length = Int(request.value(forHTTPHeaderField: "Upload-Length") ?? "0") ?? 0
            puts.append((offset, request.httpBody?.count ?? 0))
            guard Int(offset ?? "") == stored.count else { return reply(409, #"{"error":"x","offset":\#(stored.count)}"#) }
            stored.append(request.httpBody ?? Data())
            if stored.count >= length {
                complete = true
                return reply(200, #"{"state":"complete","offset":0,"path":"a/b.jpg"}"#)
            }
            return reply(202, #"{"state":"partial","offset":\#(stored.count)}"#)
        }
        return reply(200, complete ? #"{"state":"complete","offset":0}"# : #"{"state":"\#(stored.isEmpty ? "missing" : "partial")","offset":\#(stored.count)}"#)
    }
}

struct KairosHelperDestinationTests {
    private func file(_ contents: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "kairos-\(UUID().uuidString).jpg")
        try Data(contents.utf8).write(to: url)
        return url
    }

    private func destination(_ stub: HelperStub) -> KairosHelperDestination {
        KairosHelperDestination(baseURL: URL(string: "http://helper:7459")!, serverID: "s", token: "t", deviceName: "Test",
                                transport: stub, server: nil, info: KairosHelperInfo(version: "1", plexPath: nil, pathTemplate: ""),
                                chunkSize: 4)
    }

    @Test func uploadsInChunksAndResumes() async throws {
        let stub = HelperStub()
        stub.stored = Data("hell".utf8) // an earlier attempt got this far
        let url = try file("hello world")
        try await destination(stub).upload(MockData.localAssets[0], fileURL: url)
        #expect(String(decoding: stub.stored, as: UTF8.self) == "hello world")
        #expect(stub.puts.map(\.offset) == ["4", "8"])
    }

    @Test func completedAssetsAreSkipped() async throws {
        let stub = HelperStub()
        stub.complete = true
        try await destination(stub).upload(MockData.localAssets[0], fileURL: try file("x"))
        #expect(stub.puts.isEmpty)
    }

    @Test func keyFollowsTheCloudIdentifier() {
        let iPhone = LocalAsset(id: "A/L0/001", kind: .photo, filename: "a", createdAt: nil, cloudID: "same")
        let iPad = LocalAsset(id: "B/L0/001", kind: .photo, filename: "a", createdAt: nil, cloudID: "same")
        #expect(KairosHelperDestination.key(for: iPhone) == KairosHelperDestination.key(for: iPad))
        #expect(KairosHelperDestination.key(for: iPhone).count == 40)
    }

    @Test func connectShowsTheHelpersReason() async {
        struct Refusing: PlexTransport {
            func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
                (Data(#"{"error":"This Plex server has no Photos library yet."}"#.utf8),
                 HTTPURLResponse(url: request.url!, statusCode: 403, httpVersion: nil, headerFields: nil)!)
            }
        }
        await #expect(throws: KairosError.helperRefused(message: "This Plex server has no Photos library yet.")) {
            _ = try await KairosHelperDestination.connect(to: URL(string: "http://helper:7459")!, token: "t", deviceName: "Test",
                                                          server: MockPlexServerClient(), transport: Refusing())
        }
    }
}

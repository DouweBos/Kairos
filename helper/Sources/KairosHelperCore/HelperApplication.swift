// HelperApplication.swift
// KairosHelper
//
// The HTTP API the Kairos app uploads through. Version 1:
//   GET  /health                      no auth, for Docker and Unraid
//   GET  /v1/info                     what this helper writes and where Plex sees it
//   GET  /v1/assets/{key}             missing, partial (with offset) or complete (with path)
//   PUT  /v1/assets/{key}?filename=&createdAt=&device=
//        Upload-Offset / Upload-Length headers, the chunk as the body

import Foundation
import HTTPTypes
import Hummingbird

public let helperVersion = "1"

struct InfoResponse: Encodable {
    let version: String
    let plexPath: String?
    let pathTemplate: String
}

struct ErrorResponse: Codable {
    let error: String
    var offset: Int64?
}

extension HTTPField.Name {
    static let uploadOffset = Self("Upload-Offset")!
    static let uploadLength = Self("Upload-Length")!
    static let plexToken = Self("X-Plex-Token")!
}

struct AuthMiddleware<Context: RequestContext>: RouterMiddleware {
    let validator: any TokenValidating
    let plexURL: URL

    func handle(_ request: Request, context: Context, next: (Request, Context) async throws -> Response) async throws -> Response {
        guard let token = request.headers[.plexToken], !token.isEmpty else {
            return try json(ErrorResponse(error: "Sign in to Plex first."), status: .unauthorized)
        }
        // The app shows these messages as they are, so they say what to fix.
        switch await validator.verdict(for: token) {
        case .allowed:
            return try await next(request, context)
        case .rejected:
            return try json(ErrorResponse(error: "Plex didn't accept this account for this server."), status: .unauthorized)
        case .noPhotoLibrary:
            return try json(ErrorResponse(error: "This Plex server has no Photos library yet. Add one in Plex, then connect again."),
                            status: .forbidden)
        case .plexUnreachable:
            return try json(ErrorResponse(error: "The helper can't reach Plex at \(plexURL.absoluteString). Check its PLEX_URL setting."),
                            status: .badGateway)
        }
    }
}

public func buildApplication(configuration: HelperConfiguration, validator: any TokenValidating) -> some ApplicationProtocol {
    let store = AssetStore(configuration: configuration)
    let router = Router()
    router.get("health") { _, _ in "ok" }

    let api = router.group("v1").add(middleware: AuthMiddleware(validator: validator, plexURL: configuration.plexURL))
    api.get("info") { _, _ in
        try json(InfoResponse(version: helperVersion, plexPath: configuration.plexPath, pathTemplate: configuration.pathTemplate))
    }
    api.get("assets/:key") { _, context in
        do {
            return try json(try await store.state(of: context.parameters.require("key")))
        } catch StoreError.invalidKey {
            return try json(ErrorResponse(error: "Invalid asset key."), status: .badRequest)
        }
    }
    api.put("assets/:key") { request, context in
        try await upload(request, key: context.parameters.require("key"), store: store)
    }

    return Application(router: router, configuration: .init(address: .hostname(configuration.host, port: configuration.port),
                                                           serverName: "KairosHelper/\(helperVersion)"))
}

private func upload(_ request: Request, key: String, store: AssetStore) async throws -> Response {
    let query = request.uri.queryParameters
    guard let offset = request.headers[.uploadOffset].flatMap(Int64.init),
          let length = request.headers[.uploadLength].flatMap(Int64.init), length > 0, offset >= 0,
          let filename = query.get("filename"), !filename.isEmpty,
          let createdAt = query.get("createdAt").flatMap(Double.init) else {
        return try json(ErrorResponse(error: "Upload-Offset, Upload-Length, filename and createdAt are required."), status: .badRequest)
    }
    let metadata = AssetMetadata(filename: filename, createdAt: Date(timeIntervalSince1970: createdAt), device: query.get("device") ?? "Device")
    // The app sends chunks of a few megabytes, so each one fits in memory.
    let body = try await request.body.collect(upTo: 64 << 20)
    do {
        let state = try await store.append(Data(buffer: body), to: key, offset: offset, length: length, metadata: metadata)
        return try json(state, status: state.state == .complete ? .ok : .accepted)
    } catch StoreError.offsetMismatch(let expected) {
        return try json(ErrorResponse(error: "Resume from the server's offset.", offset: expected), status: .conflict)
    } catch StoreError.invalidKey {
        return try json(ErrorResponse(error: "Invalid asset key."), status: .badRequest)
    } catch StoreError.tooLarge {
        return try json(ErrorResponse(error: "The file is larger than MAX_UPLOAD_GB allows."), status: .contentTooLarge)
    } catch StoreError.diskFull {
        return try json(ErrorResponse(error: "The upload folder is running out of space (MIN_FREE_GB)."), status: HTTPResponse.Status(code: 507, reasonPhrase: "Insufficient Storage"))
    }
}

func json(_ value: some Encodable, status: HTTPResponse.Status = .ok) throws -> Response {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .withoutEscapingSlashes
    let data = try encoder.encode(value)
    return Response(status: status, headers: [.contentType: "application/json"], body: .init(byteBuffer: ByteBuffer(data: data)))
}

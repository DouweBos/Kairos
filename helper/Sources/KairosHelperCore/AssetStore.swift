// AssetStore.swift
// KairosHelper
//
// Writes uploads chunk by chunk, then files them under the path template. An asset key is stored once, ever.

import Foundation

public struct AssetState: Codable, Sendable, Equatable {
    public enum State: String, Codable, Sendable { case missing, partial, complete }

    public let state: State
    public let offset: Int64
    /// Relative to the upload root, once complete.
    public let path: String?
}

public struct AssetMetadata: Sendable {
    public var filename: String
    public var createdAt: Date
    public var device: String

    public init(filename: String, createdAt: Date, device: String) {
        self.filename = filename
        self.createdAt = createdAt
        self.device = device
    }
}

public enum StoreError: Error, Equatable {
    case invalidKey
    case offsetMismatch(expected: Int64)
    case tooLarge
    case diskFull
}

public actor AssetStore {
    private let root: URL
    private let template: String
    private let maxBytes: Int64
    private let minFreeBytes: Int64
    private let fileManager = FileManager.default

    public init(configuration: HelperConfiguration) {
        root = configuration.uploadRoot
        template = configuration.pathTemplate
        maxBytes = configuration.maxUploadBytes
        minFreeBytes = configuration.minFreeBytes
    }

    // Keys are hashes the app derives from the photo's cloud identifier, so two devices send the same key.
    static func isValid(_ key: String) -> Bool {
        (16...128).contains(key.count) && key.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
    }

    private var stateDirectory: URL { root.appending(path: ".kairos", directoryHint: .isDirectory) }
    private func indexURL(_ key: String) -> URL { stateDirectory.appending(path: "index").appending(path: key) }
    private func partialURL(_ key: String) -> URL { stateDirectory.appending(path: "partial").appending(path: key) }

    public func state(of key: String) throws -> AssetState {
        guard Self.isValid(key) else { throw StoreError.invalidKey }
        if let path = try? String(contentsOf: indexURL(key), encoding: .utf8) {
            return AssetState(state: .complete, offset: 0, path: path)
        }
        let size = (try? fileManager.attributesOfItem(atPath: partialURL(key).path)[.size] as? Int64) ?? nil
        if let size { return AssetState(state: .partial, offset: size, path: nil) }
        return AssetState(state: .missing, offset: 0, path: nil)
    }

    /// Appends `chunk` at `offset`; files the asset once `length` bytes have arrived.
    public func append(_ chunk: Data, to key: String, offset: Int64, length: Int64, metadata: AssetMetadata) throws -> AssetState {
        let current = try state(of: key)
        if current.state == .complete { return current }
        guard length <= maxBytes else { throw StoreError.tooLarge }
        guard current.offset == offset else { throw StoreError.offsetMismatch(expected: current.offset) }
        guard freeBytes() - (length - offset) >= minFreeBytes else { throw StoreError.diskFull }

        let partial = partialURL(key)
        try fileManager.createDirectory(at: partial.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !fileManager.fileExists(atPath: partial.path) { fileManager.createFile(atPath: partial.path, contents: nil) }
        let handle = try FileHandle(forWritingTo: partial)
        try handle.seek(toOffset: UInt64(offset))
        try handle.write(contentsOf: chunk)
        try handle.close()

        let received = offset + Int64(chunk.count)
        guard received >= length else { return AssetState(state: .partial, offset: received, path: nil) }
        return try finish(key, from: partial, metadata: metadata)
    }

    private func finish(_ key: String, from partial: URL, metadata: AssetMetadata) throws -> AssetState {
        let folder = Self.render(template, metadata: metadata)
        let directory = folder.isEmpty ? root : root.appending(path: folder, directoryHint: .isDirectory)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = uniqueURL(in: directory, filename: Self.sanitize(metadata.filename, fallback: "upload"))
        try fileManager.moveItem(at: partial, to: destination)
        // Plex and file browsers sort by the file's date, so it carries the photo's.
        try? fileManager.setAttributes([.modificationDate: metadata.createdAt], ofItemAtPath: destination.path)

        let relative = String(destination.path.dropFirst(root.path.count).drop { $0 == "/" })
        let index = indexURL(key)
        try fileManager.createDirectory(at: index.deletingLastPathComponent(), withIntermediateDirectories: true)
        try relative.write(to: index, atomically: true, encoding: .utf8)
        return AssetState(state: .complete, offset: 0, path: relative)
    }

    /// Never overwrites: `IMG_1.HEIC` becomes `IMG_1 (2).HEIC`.
    private func uniqueURL(in directory: URL, filename: String) -> URL {
        let base = (filename as NSString).deletingPathExtension
        let ext = (filename as NSString).pathExtension
        var candidate = directory.appending(path: filename)
        var counter = 2
        while fileManager.fileExists(atPath: candidate.path) {
            candidate = directory.appending(path: ext.isEmpty ? "\(base) (\(counter))" : "\(base) (\(counter)).\(ext)")
            counter += 1
        }
        return candidate
    }

    private func freeBytes() -> Int64 {
        let attributes = try? fileManager.attributesOfFileSystem(forPath: root.path)
        return (attributes?[.systemFreeSize] as? NSNumber)?.int64Value ?? .max
    }

    static func render(_ template: String, metadata: AssetMetadata) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: metadata.createdAt)
        let rendered = template
            .replacingOccurrences(of: "{device}", with: sanitize(metadata.device, fallback: "Device"))
            .replacingOccurrences(of: "{year}", with: String(format: "%04d", parts.year ?? 0))
            .replacingOccurrences(of: "{month}", with: String(format: "%02d", parts.month ?? 0))
            .replacingOccurrences(of: "{day}", with: String(format: "%02d", parts.day ?? 0))
        // Each segment is cleaned on its own so a template or device name can't climb out of the root.
        return rendered.split(separator: "/").map { sanitize(String($0), fallback: "_") }.joined(separator: "/")
    }

    static func sanitize(_ name: String, fallback: String) -> String {
        let cleaned = name
            .split(separator: "/").last.map(String.init) ?? ""
        let safe = cleaned
            .replacingOccurrences(of: "\0", with: "")
            .replacingOccurrences(of: "\\", with: "_")
            .trimmingCharacters(in: .whitespaces)
            .drop { $0 == "." }
        return safe.isEmpty ? fallback : String(safe.prefix(200))
    }
}

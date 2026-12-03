// HelperConfiguration.swift
// KairosHelper
//
// Settings from the container's environment, so Unraid's template and Compose set them the same way.

import Foundation

public struct HelperConfiguration: Sendable {
    /// Where uploads land inside the container; mount a folder of a Plex photo library here.
    public var uploadRoot: URL
    /// Plex Media Server as the helper reaches it, to check the uploader's token.
    public var plexURL: URL
    /// The upload root as Plex sees it, so the app can scan just that folder.
    public var plexPath: String?
    public var pathTemplate: String
    public var maxUploadBytes: Int64
    public var minFreeBytes: Int64
    public var host: String
    public var port: Int

    public init(uploadRoot: URL, plexURL: URL, plexPath: String? = nil, pathTemplate: String = "{device}/{year}/{year}-{month}",
                maxUploadBytes: Int64 = 50 << 30, minFreeBytes: Int64 = 2 << 30, host: String = "0.0.0.0", port: Int = 7459) {
        self.uploadRoot = uploadRoot
        self.plexURL = plexURL
        self.plexPath = plexPath
        self.pathTemplate = pathTemplate
        self.maxUploadBytes = maxUploadBytes
        self.minFreeBytes = minFreeBytes
        self.host = host
        self.port = port
    }

    public static func fromEnvironment(_ environment: [String: String] = ProcessInfo.processInfo.environment) throws -> Self {
        guard let plex = environment["PLEX_URL"].flatMap(URL.init(string:)) else {
            throw ConfigurationError(message: "Set PLEX_URL to your Plex Media Server, e.g. http://192.168.1.10:32400")
        }
        func gigabytes(_ key: String, _ fallback: Int64) -> Int64 {
            environment[key].flatMap(Double.init).map { Int64($0 * 1_073_741_824) } ?? fallback
        }
        return HelperConfiguration(
            uploadRoot: URL(fileURLWithPath: environment["UPLOAD_ROOT"] ?? "/photos", isDirectory: true),
            plexURL: plex,
            plexPath: environment["PLEX_PATH"].flatMap { $0.isEmpty ? nil : $0 },
            pathTemplate: environment["PATH_TEMPLATE"] ?? "{device}/{year}/{year}-{month}",
            maxUploadBytes: gigabytes("MAX_UPLOAD_GB", 50 << 30),
            minFreeBytes: gigabytes("MIN_FREE_GB", 2 << 30),
            port: environment["PORT"].flatMap(Int.init) ?? 7459
        )
    }
}

public struct ConfigurationError: Error, CustomStringConvertible {
    public let message: String
    public var description: String { message }
}

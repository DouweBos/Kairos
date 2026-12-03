// main.swift
// KairosHelper

import Foundation
import KairosHelperCore

do {
    let configuration = try HelperConfiguration.fromEnvironment()
    try FileManager.default.createDirectory(at: configuration.uploadRoot, withIntermediateDirectories: true)
    print("Kairos Helper \(helperVersion) writing to \(configuration.uploadRoot.path), checking tokens with \(configuration.plexURL)")
    let app = buildApplication(configuration: configuration, validator: PlexTokenValidator(plexURL: configuration.plexURL))
    try await app.runService()
} catch {
    FileHandle.standardError.write(Data("kairos-helper: \(error)\n".utf8))
    exit(1)
}

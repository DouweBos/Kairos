// Sync/CameraUploadDestination.swift
// KairosKit
//
// Where a sync sends each asset. The Plex transport plugs in here once the server's upload API is settled.

import Foundation

public protocol CameraUploadDestination: Sendable {
    var serverID: String { get }
    func upload(_ asset: LocalAsset, fileURL: URL) async throws
}

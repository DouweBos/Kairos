// Sync/CameraUploadDestination.swift
// KairosKit
//
// Where a sync sends each asset. Plex Media Server takes no uploads, so the Kairos Helper container receives them.

import Foundation

public protocol CameraUploadDestination: Sendable {
    var serverID: String { get }
    func upload(_ asset: LocalAsset, fileURL: URL) async throws
    /// Runs every few uploads and at the end of a sync, e.g. to have Plex scan the new files.
    func finishBatch() async
}

extension CameraUploadDestination {
    public func finishBatch() async {}
}

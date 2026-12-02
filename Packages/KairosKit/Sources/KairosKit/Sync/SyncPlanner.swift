// Sync/SyncPlanner.swift
// KairosKit

import Foundation

public struct SyncOptions: Sendable, Equatable {
    public var includesVideos: Bool
    /// Assets created before this are left alone, so enabling sync doesn't upload a whole lifetime at once.
    public var startDate: Date?

    public init(includesVideos: Bool = true, startDate: Date? = nil) {
        self.includesVideos = includesVideos
        self.startDate = startDate
    }
}

public enum SyncPlanner {
    /// The assets still to upload to `serverID`, oldest first so an interrupted sync resumes in order.
    public static func pending(_ assets: [LocalAsset], ledger: UploadLedger, serverID: String,
                               options: SyncOptions) -> [LocalAsset] {
        assets
            .filter { options.includesVideos || $0.kind == .photo }
            .filter { asset in
                guard let startDate = options.startDate else { return true }
                return (asset.createdAt ?? .distantPast) >= startDate
            }
            .filter { !ledger.contains($0, on: serverID) }
            .sorted { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) }
    }
}

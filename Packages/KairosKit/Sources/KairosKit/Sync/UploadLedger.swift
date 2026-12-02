// Sync/UploadLedger.swift
// KairosKit
//
// Which local assets already reached which server, so a sync only sends what's new.

import Foundation

public struct UploadLedger: Sendable, Codable, Equatable {
    private var uploaded: [String: Set<String>] = [:]

    public init() {}

    public func contains(_ asset: LocalAsset, on serverID: String) -> Bool {
        uploaded[serverID]?.contains(asset.id) ?? false
    }

    public func count(on serverID: String) -> Int {
        uploaded[serverID]?.count ?? 0
    }

    public mutating func record(_ asset: LocalAsset, on serverID: String) {
        uploaded[serverID, default: []].insert(asset.id)
    }

    public mutating func reset(serverID: String) {
        uploaded[serverID] = nil
    }
}

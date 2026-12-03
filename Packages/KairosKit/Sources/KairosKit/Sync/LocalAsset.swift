// Sync/LocalAsset.swift
// KairosKit

import Foundation

/// A photo or video in the device's library, described without PhotoKit so the planner stays testable.
public struct LocalAsset: Sendable, Hashable, Identifiable {
    public enum Kind: String, Sendable, Codable { case photo, video }

    /// PhotoKit's local identifier.
    public let id: String
    public let kind: Kind
    public let filename: String
    public let createdAt: Date?
    /// iCloud Photos' identifier, the same on every device signed in to the library.
    public let cloudID: String?

    public init(id: String, kind: Kind, filename: String, createdAt: Date?, cloudID: String? = nil) {
        self.id = id
        self.kind = kind
        self.filename = filename
        self.createdAt = createdAt
        self.cloudID = cloudID
    }
}

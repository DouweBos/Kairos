// Models/PhotoLibrary.swift
// KairosKit

import Foundation

/// A photo library section on a server.
public struct PhotoLibrary: Sendable, Hashable, Identifiable {
    public let id: String
    public let title: String

    public init(id: String, title: String) {
        self.id = id
        self.title = title
    }
}

/// A photo, video or album in a photo library.
public struct PhotoItem: Sendable, Hashable, Identifiable {
    public enum Kind: String, Sendable {
        case photo, clip, album
    }

    public let id: String
    public let kind: Kind
    public let title: String
    /// Server-relative path of the thumbnail, fed to the photo transcoder.
    public let thumb: String?
    public let takenAt: Date?

    public init(id: String, kind: Kind, title: String, thumb: String?, takenAt: Date?) {
        self.id = id
        self.kind = kind
        self.title = title
        self.thumb = thumb
        self.takenAt = takenAt
    }
}

/// One page of a library listing.
public struct PhotoPage: Sendable, Equatable {
    public let items: [PhotoItem]
    public let start: Int
    public let totalSize: Int

    public init(items: [PhotoItem], start: Int, totalSize: Int) {
        self.items = items
        self.start = start
        self.totalSize = totalSize
    }

    public var hasMore: Bool { start + items.count < totalSize }
}

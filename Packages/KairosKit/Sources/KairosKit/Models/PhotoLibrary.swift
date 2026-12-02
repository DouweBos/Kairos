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
    /// Server-relative path of the original file, for photos.
    public let original: String?
    public let takenAt: Date?
    public let pixelSize: PixelSize?
    public let duration: TimeInterval?
    public let isFavorite: Bool
    /// Number of children, for albums.
    public let childCount: Int?

    public init(id: String, kind: Kind, title: String, thumb: String?, original: String? = nil, takenAt: Date?,
                pixelSize: PixelSize? = nil, duration: TimeInterval? = nil, isFavorite: Bool = false, childCount: Int? = nil) {
        self.id = id
        self.kind = kind
        self.title = title
        self.thumb = thumb
        self.original = original
        self.takenAt = takenAt
        self.pixelSize = pixelSize
        self.duration = duration
        self.isFavorite = isFavorite
        self.childCount = childCount
    }

    /// Width over height; square when the server didn't say.
    public var aspectRatio: CGFloat {
        guard let pixelSize, pixelSize.height > 0 else { return 1 }
        return CGFloat(pixelSize.width) / CGFloat(pixelSize.height)
    }
}

public struct PixelSize: Sendable, Hashable {
    public let width: Int
    public let height: Int

    public init(width: Int, height: Int) {
        self.width = width
        self.height = height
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

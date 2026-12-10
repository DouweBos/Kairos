// Sync/PlexCompatibleImage.swift
// KairosKit

import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Plex Media Server can't read HEIC/HEIF, so those are re-encoded as JPEG before upload.
nonisolated public enum PlexCompatibleImage {
    public static func needsConversion(_ url: URL) -> Bool {
        guard let type = UTType(filenameExtension: url.pathExtension) else { return false }
        return type.conforms(to: .heic) || type.conforms(to: .heif)
    }

    /// Writes a JPEG next to `url` with its metadata (EXIF, GPS, orientation) kept, and returns its URL.
    public static func jpeg(from url: URL, quality: Double = 0.9) throws -> URL {
        let output = url.deletingPathExtension().appendingPathExtension("jpg")
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let destination = CGImageDestinationCreateWithURL(output as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw KairosError.uploadFailed(filename: url.lastPathComponent)
        }
        let options = [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary
        CGImageDestinationAddImageFromSource(destination, source, 0, options)
        guard CGImageDestinationFinalize(destination) else { throw KairosError.uploadFailed(filename: url.lastPathComponent) }
        return output
    }
}

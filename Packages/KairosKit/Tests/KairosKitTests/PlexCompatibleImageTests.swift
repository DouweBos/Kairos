// PlexCompatibleImageTests.swift
// KairosKitTests
//
// HEIC becomes a JPEG that keeps its capture date and location.

import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import KairosKit

struct PlexCompatibleImageTests {
    private func makeHEIC() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "kairos-\(UUID().uuidString)/IMG_0001.HEIC")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let context = try #require(CGContext(data: nil, width: 64, height: 48, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(CGColor(red: 0.2, green: 0.5, blue: 0.8, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 64, height: 48))
        let image = try #require(context.makeImage())
        let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.heic.identifier as CFString, 1, nil))
        let metadata: [CFString: Any] = [
            kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: "2019:07:03 10:15:00"],
            kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 52.37, kCGImagePropertyGPSLatitudeRef: "N"],
        ]
        CGImageDestinationAddImage(destination, image, metadata as CFDictionary)
        #expect(CGImageDestinationFinalize(destination))
        return url
    }

    @Test func onlyHEICNeedsConversion() {
        #expect(PlexCompatibleImage.needsConversion(URL(filePath: "/a/IMG_1.HEIC")))
        #expect(PlexCompatibleImage.needsConversion(URL(filePath: "/a/IMG_1.heif")))
        #expect(!PlexCompatibleImage.needsConversion(URL(filePath: "/a/IMG_1.JPG")))
        #expect(!PlexCompatibleImage.needsConversion(URL(filePath: "/a/IMG_1.MOV")))
    }

    @Test func convertsToJPEGKeepingMetadata() throws {
        let jpeg = try PlexCompatibleImage.jpeg(from: try makeHEIC())
        #expect(jpeg.lastPathComponent == "IMG_0001.jpg")
        let source = try #require(CGImageSourceCreateWithURL(jpeg as CFURL, nil))
        #expect(CGImageSourceGetType(source) as String? == UTType.jpeg.identifier)
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any]
        #expect(exif?[kCGImagePropertyExifDateTimeOriginal] as? String == "2019:07:03 10:15:00")
        let gps = properties[kCGImagePropertyGPSDictionary] as? [CFString: Any]
        #expect(gps?[kCGImagePropertyGPSLatitude] as? Double == 52.37)
    }
}

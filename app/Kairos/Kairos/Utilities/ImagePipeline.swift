// Utilities/ImagePipeline.swift
// Kairos
//
// Fetches, downsamples and caches photos. AsyncImage keeps nothing, so scrolling back would refetch every tile.

import Foundation
import ImageIO

nonisolated final class ImagePipeline: Sendable {
    static let shared = ImagePipeline()

    private final class Box {
        let image: CGImage
        init(_ image: CGImage) { self.image = image }
    }

    nonisolated(unsafe) private let cache: NSCache<NSURL, Box> = {
        let cache = NSCache<NSURL, Box>()
        cache.totalCostLimit = 256 * 1024 * 1024
        return cache
    }()

    private let session: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = URLCache(memoryCapacity: 0, diskCapacity: 512 * 1024 * 1024)
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        return URLSession(configuration: configuration)
    }()

    nonisolated func cached(_ url: URL) -> CGImage? {
        cache.object(forKey: url as NSURL)?.image
    }

    nonisolated func image(for url: URL, maxPixelSize: Int) async throws -> CGImage {
        if let image = cached(url) { return image }
        let (data, _) = try await session.data(from: url)
        try Task.checkCancellation()
        guard let image = Self.downsample(data, maxPixelSize: maxPixelSize) else { throw URLError(.cannotDecodeContentData) }
        cache.setObject(Box(image), forKey: url as NSURL, cost: image.bytesPerRow * image.height)
        return image
    }

    nonisolated private static func downsample(_ data: Data, maxPixelSize: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

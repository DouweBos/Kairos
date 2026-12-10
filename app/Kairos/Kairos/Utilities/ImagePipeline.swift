// Utilities/ImagePipeline.swift
// Kairos
//
// Fetches, downsamples and caches photos. AsyncImage keeps nothing, so scrolling back would refetch every tile.

import Foundation
import ImageIO
import Synchronization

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

    /// Prefetches share their download with a view that asks for the same image meanwhile.
    private let prefetches = Mutex<[URL: Task<CGImage, any Error>]>([:])

    nonisolated func prefetch(_ url: URL, maxPixelSize: Int) {
        guard cached(url) == nil else { return }
        prefetches.withLock { tasks in
            guard tasks[url] == nil else { return }
            tasks[url] = Task {
                defer { self.prefetches.withLock { $0[url] = nil } }
                return try await self.load(url, maxPixelSize: maxPixelSize)
            }
        }
    }

    @concurrent nonisolated func image(for url: URL, maxPixelSize: Int) async throws -> CGImage {
        if let image = cached(url) { return image }
        if let prefetch = prefetches.withLock({ $0[url] }) { return try await prefetch.value }
        return try await load(url, maxPixelSize: maxPixelSize)
    }

    @concurrent nonisolated private func load(_ url: URL, maxPixelSize: Int) async throws -> CGImage {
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

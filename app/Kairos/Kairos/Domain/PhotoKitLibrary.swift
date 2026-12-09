// Domain/PhotoKitLibrary.swift
// Kairos

import Foundation
import KairosKit
import Photos
#if os(macOS)
import AppKit
#else
import UIKit
#endif

final class PhotoKitLibrary: LocalPhotoLibraryProtocol {
    var isAuthorized: Bool {
        [.authorized, .limited].contains(PHPhotoLibrary.authorizationStatus(for: .readWrite))
    }

    func requestAuthorization() async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        return status == .authorized || status == .limited
    }

    func assets() async -> [LocalAsset] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        let result = PHAsset.fetchAssets(with: options)
        var assets: [LocalAsset] = []
        assets.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in
            guard asset.mediaType == .image || asset.mediaType == .video else { return }
            // Reading PHAssetResource per asset is slow; the filename only matters at upload time.
            assets.append(LocalAsset(id: asset.localIdentifier, kind: asset.mediaType == .video ? .video : .photo,
                                     filename: asset.localIdentifier, createdAt: asset.creationDate))
        }
        // Cloud identifiers match across devices on one iCloud library, so the helper stores each photo once.
        let mappings = PHPhotoLibrary.shared().cloudIdentifierMappings(forLocalIdentifiers: assets.map(\.id))
        return assets.map { asset in
            guard case .success(let cloud) = mappings[asset.id] else { return asset }
            return LocalAsset(id: asset.id, kind: asset.kind, filename: asset.filename, createdAt: asset.createdAt,
                              cloudID: cloud.stringValue)
        }
    }

    func thumbnail(for asset: LocalAsset, size: Int) async -> CGImage? {
        guard let phAsset = PHAsset.fetchAssets(withLocalIdentifiers: [asset.id], options: nil).firstObject else { return nil }
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        let target = CGSize(width: size, height: size)
        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestImage(for: phAsset, targetSize: target, contentMode: .aspectFill, options: options) { image, _ in
                #if os(macOS)
                continuation.resume(returning: image?.cgImage(forProposedRect: nil, context: nil, hints: nil))
                #else
                continuation.resume(returning: image?.cgImage)
                #endif
            }
        }
    }

    func exportFile(for asset: LocalAsset) async throws -> URL {
        guard let phAsset = PHAsset.fetchAssets(withLocalIdentifiers: [asset.id], options: nil).firstObject,
              let (resource, filename) = Self.uploadResource(for: phAsset) else {
            throw KairosError.uploadFailed(filename: asset.filename)
        }
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).appending(path: filename)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let options = PHAssetResourceRequestOptions()
        options.isNetworkAccessAllowed = true
        try await PHAssetResourceManager.default().writeData(for: resource, toFile: url, options: options)
        guard PlexCompatibleImage.needsConversion(url) else { return url }
        let jpeg = try PlexCompatibleImage.jpeg(from: url)
        try? FileManager.default.removeItem(at: url)
        return jpeg
    }

    /// The edited version when there is one, named like the original (an edit's own name is FullSizeRender).
    private static func uploadResource(for asset: PHAsset) -> (PHAssetResource, String)? {
        let resources = PHAssetResource.assetResources(for: asset)
        let (edited, original): (PHAssetResourceType, PHAssetResourceType) = asset.mediaType == .video
            ? (.fullSizeVideo, .video) : (.fullSizePhoto, .photo)
        guard let source = resources.first(where: { $0.type == original }) ?? resources.first else { return nil }
        let chosen = resources.first(where: { $0.type == edited }) ?? source
        let base = (source.originalFilename as NSString).deletingPathExtension
        let ext = (chosen.originalFilename as NSString).pathExtension
        return (chosen, ext.isEmpty ? source.originalFilename : "\(base).\(ext)")
    }
}

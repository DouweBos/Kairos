// Domain/PhotoKitLibrary.swift
// Kairos

import Foundation
import KairosKit
import Photos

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
        return assets
    }

    func exportFile(for asset: LocalAsset) async throws -> URL {
        guard let phAsset = PHAsset.fetchAssets(withLocalIdentifiers: [asset.id], options: nil).firstObject,
              let resource = PHAssetResource.assetResources(for: phAsset).first else {
            throw KairosError.uploadFailed(filename: asset.filename)
        }
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).appending(path: resource.originalFilename)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let options = PHAssetResourceRequestOptions()
        options.isNetworkAccessAllowed = true
        try await PHAssetResourceManager.default().writeData(for: resource, toFile: url, options: options)
        return url
    }
}

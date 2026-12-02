// Mocks/MockLocalPhotoLibrary.swift
// Kairos

import Foundation
import KairosKit

final class MockLocalPhotoLibrary: LocalPhotoLibraryProtocol {
    var isAuthorized = true
    var stored = MockData.localAssets

    func requestAuthorization() async -> Bool { isAuthorized }
    func assets() async -> [LocalAsset] { stored }

    func exportFile(for asset: LocalAsset) async throws -> URL {
        FileManager.default.temporaryDirectory.appending(path: asset.filename)
    }
}

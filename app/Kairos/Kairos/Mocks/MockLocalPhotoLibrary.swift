// Mocks/MockLocalPhotoLibrary.swift
// Kairos

import CoreGraphics
import Foundation
import KairosKit

final class MockLocalPhotoLibrary: LocalPhotoLibraryProtocol {
    var isAuthorized = true
    var stored = MockData.localAssets

    func requestAuthorization() async -> Bool { isAuthorized }
    func assets() async -> [LocalAsset] { stored }

    func thumbnail(for asset: LocalAsset, size: Int) async -> CGImage? { nil }

    func exportFile(for asset: LocalAsset) async throws -> URL {
        FileManager.default.temporaryDirectory.appending(path: asset.filename)
    }
}

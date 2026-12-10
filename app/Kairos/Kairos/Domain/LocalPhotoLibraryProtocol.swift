// Domain/LocalPhotoLibraryProtocol.swift
// Kairos

import CoreGraphics
import Foundation
import KairosKit

/// The device's camera roll, as far as sync needs it.
protocol LocalPhotoLibraryProtocol {
    var isAuthorized: Bool { get }
    func requestAuthorization() async -> Bool
    func assets() async -> [LocalAsset]
    func thumbnail(for asset: LocalAsset, size: Int) async -> CGImage?
    /// Writes the asset to a file in its own temporary folder; the caller removes it after upload.
    func exportFile(for asset: LocalAsset) async throws -> URL
}

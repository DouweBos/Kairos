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
    /// Writes the asset's original to a temporary file for upload.
    func exportFile(for asset: LocalAsset) async throws -> URL
}

// Views/Sync/SyncViewModel.swift
// Kairos
//
// Camera upload: what's new in the camera roll, and sending it to the server.

import CoreGraphics
import Foundation
import KairosKit
import Observation

@MainActor
@Observable
final class SyncViewModel {
    private(set) var pending: [LocalAsset] = []
    private(set) var uploadedCount = 0
    private(set) var isSyncing = false
    private(set) var progress: (done: Int, total: Int)?
    private(set) var errorMessage: String?
    private(set) var isAuthorized: Bool
    private(set) var includesVideos: Bool

    let serverID: String
    private let localLibrary: any LocalPhotoLibraryProtocol
    private let destination: (any CameraUploadDestination)?
    private var ledger: UploadLedger
    private let defaults: UserDefaults

    private static let ledgerKey = "uploadLedger"

    init(serverID: String, localLibrary: any LocalPhotoLibraryProtocol, destination: (any CameraUploadDestination)?,
         defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.serverID = serverID
        self.localLibrary = localLibrary
        self.destination = destination
        self.isAuthorized = localLibrary.isAuthorized
        self.includesVideos = defaults.object(forKey: KairosPreferences.Key.syncVideos) as? Bool ?? true
        let data = defaults.data(forKey: Self.ledgerKey)
        self.ledger = data.flatMap { try? JSONDecoder().decode(UploadLedger.self, from: $0) } ?? UploadLedger()
        self.uploadedCount = ledger.count(on: serverID)
    }

    var canUpload: Bool { destination != nil }

    /// Share of the camera roll already on the server.
    var backedUpFraction: Double {
        let total = uploadedCount + pending.count
        return total == 0 ? 1 : Double(uploadedCount) / Double(total)
    }

    func thumbnail(for asset: LocalAsset) async -> CGImage? {
        await localLibrary.thumbnail(for: asset, size: 200)
    }

    func requestAccess() async {
        isAuthorized = await localLibrary.requestAuthorization()
        await refresh()
    }

    func refresh() async {
        guard isAuthorized else { return }
        let assets = await localLibrary.assets()
        pending = SyncPlanner.pending(assets, ledger: ledger, serverID: serverID, options: SyncOptions(includesVideos: includesVideos))
        uploadedCount = ledger.count(on: serverID)
    }

    func setIncludesVideos(_ value: Bool) async {
        includesVideos = value
        defaults.set(value, forKey: KairosPreferences.Key.syncVideos)
        await refresh()
    }

    func syncNow() async {
        guard !isSyncing else { return }
        guard let destination else {
            errorMessage = "Uploading to Plex isn't available yet."
            return
        }
        await refresh()
        isSyncing = true
        errorMessage = nil
        defer {
            isSyncing = false
            progress = nil
        }
        let batch = pending
        for (index, asset) in batch.enumerated() {
            progress = (index, batch.count)
            do {
                let file = try await localLibrary.exportFile(for: asset)
                try await destination.upload(asset, fileURL: file)
                ledger.record(asset, on: serverID)
                saveLedger()
            } catch {
                errorMessage = error.localizedDescription
                break
            }
        }
        await refresh()
    }

    func dismissError() {
        errorMessage = nil
    }

    private func saveLedger() {
        defaults.set(try? JSONEncoder().encode(ledger), forKey: Self.ledgerKey)
    }
}

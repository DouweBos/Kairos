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

    private(set) var helperURL: URL?
    private(set) var isConnecting = false

    let serverID: String
    /// Where the helper probably runs: the Plex server's own LAN address.
    let suggestedHelperAddress: String
    private let localLibrary: any LocalPhotoLibraryProtocol
    private var destination: (any CameraUploadDestination)?
    private let connectHelper: ((URL) async throws -> any CameraUploadDestination)?
    private var ledger: UploadLedger
    private let defaults: UserDefaults

    private static let ledgerKey = "uploadLedger"
    private static func helperKey(_ serverID: String) -> String { "helperURL.\(serverID)" }

    init(serverID: String, localLibrary: any LocalPhotoLibraryProtocol, destination: (any CameraUploadDestination)?,
         connectHelper: ((URL) async throws -> any CameraUploadDestination)? = nil, suggestedHelperAddress: String = "",
         defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.connectHelper = connectHelper
        self.suggestedHelperAddress = suggestedHelperAddress
        self.helperURL = defaults.url(forKey: Self.helperKey(serverID))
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

    /// Checks the helper at `address` accepts this account, then uploads go there.
    func connect(to address: String) async {
        let trimmed = address.trimmingCharacters(in: .whitespaces)
        guard let connectHelper, let url = URL(string: trimmed.contains("://") ? trimmed : "http://\(trimmed)") else {
            errorMessage = "Enter the helper's address, e.g. http://192.168.1.10:7459."
            return
        }
        isConnecting = true
        defer { isConnecting = false }
        do {
            destination = try await connectHelper(url)
            helperURL = url
            errorMessage = nil
            defaults.set(url, forKey: Self.helperKey(serverID))
        } catch KairosError.helperRefused(let message) {
            errorMessage = message
        } catch {
            errorMessage = "Couldn't connect to the helper at \(url.host() ?? trimmed): \(error.localizedDescription)"
        }
    }

    func disconnectHelper() {
        destination = nil
        helperURL = nil
        defaults.removeObject(forKey: Self.helperKey(serverID))
    }

    func refresh() async {
        if destination == nil, let helperURL, let connectHelper {
            destination = try? await connectHelper(helperURL)
        }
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
            errorMessage = "Connect the Kairos Helper first."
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
        var sent = 0
        for (index, asset) in batch.enumerated() {
            progress = (index, batch.count)
            do {
                let file = try await localLibrary.exportFile(for: asset)
                try await destination.upload(asset, fileURL: file)
                ledger.record(asset, on: serverID)
                saveLedger()
                sent += 1
            } catch {
                errorMessage = error.localizedDescription
                break
            }
        }
        if sent > 0 { await destination.finishBatch() }
        await refresh()
    }

    func dismissError() {
        errorMessage = nil
    }

    private func saveLedger() {
        defaults.set(try? JSONEncoder().encode(ledger), forKey: Self.ledgerKey)
    }
}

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
    /// Called each time Plex has been asked to scan new uploads, so the library can pick them up.
    @ObservationIgnored var didAskPlexToScan: (() -> Void)?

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

    /// One line for under the Collections title, like Photos' iCloud status.
    var statusLine: String? {
        if isSyncing, let progress { return "Backing Up \(progress.done.formatted()) of \(progress.total.formatted())\u{2026}" }
        guard canUpload, isAuthorized else { return nil }
        if pending.isEmpty { return uploadedCount == 0 ? nil : "Backed Up" }
        return "\(pending.count.formatted()) Waiting to Back Up"
    }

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
        progress = (0, batch.count)
        await withTaskGroup(of: Result<LocalAsset, any Error>.self) { group in
            var queue = batch[...]
            func startNext() {
                guard let asset = queue.popFirst() else { return }
                group.addTask { @MainActor in
                    do {
                        try await self.upload(asset, to: destination)
                        return .success(asset)
                    } catch {
                        return .failure(error)
                    }
                }
            }
            for _ in 0..<Self.parallelUploads { startNext() }
            for await result in group {
                switch result {
                case .success(let asset):
                    ledger.record(asset, on: serverID)
                    sent += 1
                    progress = (sent, batch.count)
                    if sent.isMultiple(of: 25) {
                        saveLedger()
                        Task { await self.askPlexToScan(destination) }
                    }
                    startNext()
                case .failure(let error):
                    // One failure stops the run; what's in flight finishes or is cancelled, and the rest stays pending.
                    if errorMessage == nil, !(error is CancellationError) { errorMessage = error.localizedDescription }
                    queue.removeAll()
                    group.cancelAll()
                }
            }
        }
        saveLedger()
        if sent > 0 { await askPlexToScan(destination) }
        await refresh()
    }

    /// Scans as the run goes, not only at its end, so new photos show up in the library while backing up.
    private func askPlexToScan(_ destination: any CameraUploadDestination) async {
        await destination.finishBatch()
        didAskPlexToScan?()
    }

    private static let parallelUploads = 3

    private func upload(_ asset: LocalAsset, to destination: any CameraUploadDestination) async throws {
        let file = try await localLibrary.exportFile(for: asset)
        defer {
            try? FileManager.default.removeItem(at: file)
            // Only the export's own folder; rmdir leaves anything non-empty alone.
            rmdir(file.deletingLastPathComponent().path)
        }
        try await destination.upload(asset, fileURL: file)
    }

    func dismissError() {
        errorMessage = nil
    }

    private func saveLedger() {
        defaults.set(try? JSONEncoder().encode(ledger), forKey: Self.ledgerKey)
    }
}

// SyncPlannerTests.swift
// KairosKitTests
//
// A sync sends only what the server doesn't have yet, oldest first, within the user's options.

import Foundation
import Testing
@testable import KairosKit

struct SyncPlannerTests {
    private let serverID = MockData.server.id
    private let assets = MockData.localAssets

    @Test func everythingIsPendingOnAFreshLedger() {
        let pending = SyncPlanner.pending(assets.reversed(), ledger: UploadLedger(), serverID: serverID, options: SyncOptions())
        #expect(pending == assets)
    }

    @Test func recordedAssetsAreSkippedPerServer() {
        var ledger = UploadLedger()
        ledger.record(assets[0], on: serverID)
        ledger.record(assets[1], on: "other-server")

        let pending = SyncPlanner.pending(assets, ledger: ledger, serverID: serverID, options: SyncOptions())
        #expect(!pending.contains(assets[0]))
        #expect(pending.contains(assets[1]))
        #expect(ledger.count(on: serverID) == 1)
    }

    @Test func videosAndOlderAssetsCanBeLeftOut() throws {
        let start = try #require(assets[5].createdAt)
        let options = SyncOptions(includesVideos: false, startDate: start)
        let pending = SyncPlanner.pending(assets, ledger: UploadLedger(), serverID: serverID, options: options)
        #expect(pending.allSatisfy { $0.kind == .photo && ($0.createdAt ?? .distantPast) >= start })
        #expect(pending.first == assets[5])
    }
}

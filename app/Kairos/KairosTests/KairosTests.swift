// KairosTests.swift
// KairosTests
//
// The session signs in, picks the only server and wires the view models; sync uploads only what's new.

import Foundation
import KairosKit
import Testing
@testable import Kairos

@MainActor
struct AppSessionTests {
    @Test func mockSignInReachesTheLibrary() async throws {
        let session = AppSession.mock()
        await session.start()
        #expect(session.phase == .ready)
        let library = try #require(session.library)
        #expect(library.selectedLibrary == MockData.libraries.first)
        // The first page shows at once; the rest of the timeline streams in after.
        #expect(!library.items.isEmpty)
        #expect(library.totalCount == MockData.items.count)
    }

    @Test func signOutDropsTheViewModels() async {
        let session = AppSession.mock()
        await session.start()
        session.signOut()
        #expect(session.phase == .signedOut)
        #expect(session.library == nil)
        #expect(session.sync == nil)
    }
}

@MainActor
struct SyncViewModelTests {
    private func makeDefaults() -> UserDefaults {
        let name = "KairosTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func syncUploadsPendingAssetsOnce() async {
        let destination = MockCameraUploadDestination()
        let viewModel = SyncViewModel(serverID: MockData.server.id, localLibrary: MockLocalPhotoLibrary(),
                                      destination: destination, defaults: makeDefaults())
        await viewModel.syncNow()
        #expect(destination.uploaded.count == MockData.localAssets.count)
        #expect(viewModel.pending.isEmpty)

        await viewModel.syncNow()
        #expect(destination.uploaded.count == MockData.localAssets.count)
    }

    @Test func failedUploadStopsAndStaysPending() async {
        let destination = MockCameraUploadDestination()
        destination.failingIDs = [MockData.localAssets[2].id]
        let viewModel = SyncViewModel(serverID: MockData.server.id, localLibrary: MockLocalPhotoLibrary(),
                                      destination: destination, defaults: makeDefaults())
        await viewModel.syncNow()
        // Uploads run in parallel, so how many finish before the failure stops the run varies.
        #expect(!destination.uploaded.contains { $0.id == MockData.localAssets[2].id })
        #expect(viewModel.pending.contains { $0.id == MockData.localAssets[2].id })
        #expect(destination.uploaded.count < MockData.localAssets.count)
        #expect(viewModel.pending.count == MockData.localAssets.count - destination.uploaded.count)
        #expect(viewModel.errorMessage != nil)
    }

    @Test func connectingAHelperEnablesUploadsAndIsRemembered() async {
        let defaults = makeDefaults()
        let destination = MockCameraUploadDestination()
        let viewModel = SyncViewModel(serverID: "s", localLibrary: MockLocalPhotoLibrary(), destination: nil,
                                      connectHelper: { _ in destination }, defaults: defaults)
        #expect(!viewModel.canUpload)
        await viewModel.connect(to: "192.168.1.10:7459")
        #expect(viewModel.canUpload)
        #expect(viewModel.helperURL?.absoluteString == "http://192.168.1.10:7459")

        let reopened = SyncViewModel(serverID: "s", localLibrary: MockLocalPhotoLibrary(), destination: nil,
                                     connectHelper: { _ in destination }, defaults: defaults)
        await reopened.refresh()
        #expect(reopened.canUpload)
    }

    @Test func noDestinationExplainsInsteadOfUploading() async {
        let viewModel = SyncViewModel(serverID: "s", localLibrary: MockLocalPhotoLibrary(), destination: nil,
                                      defaults: makeDefaults())
        await viewModel.syncNow()
        #expect(viewModel.errorMessage != nil)
        #expect(viewModel.uploadedCount == 0)
    }
}

@MainActor
struct MockSessionSyncTests {
    @Test func mockSessionHasPendingUploads() async throws {
        let session = AppSession.mock()
        await session.start()
        let sync = try #require(session.sync)
        await sync.refresh()
        #expect(sync.isAuthorized)
        #expect(sync.includesVideos)
        #expect(sync.pending.count == MockData.localAssets.count)
    }
}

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
        #expect(library.items.count == MockData.items.count)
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
        #expect(destination.uploaded.count == 2)
        #expect(viewModel.pending.count == MockData.localAssets.count - 2)
        #expect(viewModel.errorMessage != nil)
    }

    @Test func noDestinationExplainsInsteadOfUploading() async {
        let viewModel = SyncViewModel(serverID: "s", localLibrary: MockLocalPhotoLibrary(), destination: nil,
                                      defaults: makeDefaults())
        await viewModel.syncNow()
        #expect(viewModel.errorMessage != nil)
        #expect(viewModel.uploadedCount == 0)
    }
}

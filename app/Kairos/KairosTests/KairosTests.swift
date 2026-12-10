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

/// A server whose library grows while the test runs, as Plex's does while a backup is scanned in.
private final class GrowingServer: PlexServerClientProtocol, @unchecked Sendable {
    let server = MockData.server
    var all: [PhotoItem]
    init(_ items: [PhotoItem]) { all = items }

    func photoLibraries() async throws -> [PhotoLibrary] { MockData.libraries }
    func items(in library: PhotoLibrary, start: Int, size: Int) async throws -> PhotoPage {
        PhotoPage(items: Array(all.dropFirst(start).prefix(size)), start: start, totalSize: all.count)
    }
    func recentlyAdded(in library: PhotoLibrary, count: Int) async throws -> PhotoPage {
        PhotoPage(items: Array(all.reversed().prefix(count)), start: 0, totalSize: all.count)
    }
    func albums(in library: PhotoLibrary) async throws -> [PhotoItem] { [] }
    func children(of album: PhotoItem) async throws -> [PhotoItem] { [] }
    func details(of item: PhotoItem) async throws -> PhotoDetails { PhotoDetails() }
    func setFavorite(_ isFavorite: Bool, for item: PhotoItem) async throws {}
    func scan(path: String) async throws -> Bool { true }
    func thumbnailURL(for item: PhotoItem, size: Int) -> URL? { nil }
    func imageURL(for item: PhotoItem, maxPixelSize: Int) -> URL? { nil }
}

@MainActor
struct LibraryArrivalsTests {
    private func photo(_ id: Int) -> PhotoItem {
        PhotoItem(id: "\(id)", kind: .photo, title: "\(id)", thumb: nil, takenAt: Date(timeIntervalSince1970: Double(id) * 86_400))
    }

    @Test func newUploadsJoinTheTimelineWithoutAReload() async {
        let server = GrowingServer((1...5).map(photo))
        let library = LibraryViewModel(client: server)
        await library.refresh()
        #expect(library.items.count == 5)

        server.all += [photo(6), photo(7)]
        await library.pickUpNewItems()
        #expect(library.items.map(\.id).suffix(2) == ["7", "6"])
        #expect(library.totalCount == 7)
        #expect(library.timeline.map(\.id).suffix(2) == ["6", "7"])
    }
}

@MainActor
struct ViewerFavoriteTests {
    @Test func favoritingReachesTheLibrary() async {
        let viewer = PhotoViewerModel()
        let item = MockData.items[0].withFavorite(false)
        var changed: PhotoItem?
        viewer.didChangeFavorite = { changed = $0 }
        viewer.present(item, in: [item], client: MockPlexServerClient())
        await viewer.toggleFavorite()
        #expect(viewer.current?.isFavorite == true)
        #expect(changed?.id == item.id && changed?.isFavorite == true)
    }
}

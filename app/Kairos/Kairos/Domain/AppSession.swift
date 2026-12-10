// Domain/AppSession.swift
// Kairos
//
// Sign-in, the chosen server, and the view models that need one.

import Foundation
import KairosKit
import Observation

@MainActor
@Observable
final class AppSession {
    enum Phase: Equatable {
        case signedOut
        case awaitingPin(PlexPin)
        case choosingServer([PlexServer])
        case connecting
        /// Reconnecting a saved session: the tabs show while the server loads, the way Photos opens straight to the grid.
        case restoring
        case ready
    }

    private(set) var phase: Phase = .signedOut
    private(set) var errorMessage: String?
    private(set) var library: LibraryViewModel?
    private(set) var albums: AlbumsViewModel?
    let viewer = PhotoViewerModel()
    private(set) var sync: SyncViewModel?
    private(set) var selectedTab: AppTab = LaunchOptions.tab ?? .library
    private(set) var searchQuery = ""

    private let accountService: any PlexAccountServiceProtocol
    private let connect: (PlexServer) async throws -> any PlexServerClientProtocol
    private let localLibrary: any LocalPhotoLibraryProtocol
    private let destination: (PlexServer) -> (any CameraUploadDestination)?
    private let connectHelper: (URL, any PlexServerClientProtocol) async throws -> any CameraUploadDestination
    @ObservationIgnored private var signInTask: Task<Void, Never>?

    private enum StoreKey {
        static let token = "plexToken"
        static let serverID = "selectedServerID"
    }

    init(accountService: any PlexAccountServiceProtocol,
         connect: @escaping (PlexServer) async throws -> any PlexServerClientProtocol,
         localLibrary: any LocalPhotoLibraryProtocol,
         destination: @escaping (PlexServer) -> (any CameraUploadDestination)?,
         connectHelper: @escaping (URL, any PlexServerClientProtocol) async throws -> any CameraUploadDestination) {
        self.accountService = accountService
        self.connect = connect
        self.localLibrary = localLibrary
        self.destination = destination
        self.connectHelper = connectHelper
        phase = token == nil ? .signedOut : .restoring
    }

    static func live() -> AppSession {
        if LaunchOptions.usesMockServer { return mock() }
        let info = PlexClientInfo.kairos
        // Plex takes no uploads; they go through the Kairos Helper once the user connects one.
        return AppSession(accountService: PlexAccountService(client: info),
                          connect: { try await PlexServerClient.connect(to: $0, client: info) },
                          localLibrary: PhotoKitLibrary(),
                          destination: { _ in nil },
                          connectHelper: { url, server in
                              try await KairosHelperDestination.connect(to: url, token: server.server.accessToken ?? "",
                                                                        deviceName: info.deviceName, server: server)
                          })
    }

    static func mock() -> AppSession {
        let destination = MockCameraUploadDestination()
        destination.delay = .milliseconds(250)
        let session = AppSession(accountService: MockPlexAccountService(), connect: { _ in MockPlexServerClient() },
                                 localLibrary: MockLocalPhotoLibrary(), destination: { _ in destination },
                                 connectHelper: { _, _ in destination })
        session.isMock = true
        session.phase = session.token == nil ? .signedOut : .restoring
        return session
    }

    @ObservationIgnored private var isMock = false
    @ObservationIgnored private var mockToken: String? = LaunchOptions.startsSignedOut ? nil : "mock-token"

    private var token: String? {
        get { isMock ? mockToken : KeychainStore.string(for: StoreKey.token) }
        set { if isMock { mockToken = newValue } else { KeychainStore.set(newValue, for: StoreKey.token) } }
    }

    /// Restores the last session, then runs `-KairosAction` once ready.
    func start() async {
        if let token { await loadServers(token: token) }
        if phase == .ready, let action = LaunchOptions.action { await handle(action) }
    }

    func signIn() {
        errorMessage = nil
        signInTask?.cancel()
        signInTask = Task {
            do {
                let pin = try await accountService.createPin()
                phase = .awaitingPin(pin)
                while !Task.isCancelled {
                    if let token = try await accountService.authToken(for: pin) {
                        self.token = token
                        await loadServers(token: token)
                        return
                    }
                    try await Task.sleep(for: .seconds(3))
                }
            } catch is CancellationError {
            } catch {
                fail(error)
            }
        }
    }

    func cancelSignIn() {
        signInTask?.cancel()
        phase = .signedOut
    }

    func choose(_ server: PlexServer) async {
        if phase != .restoring { phase = .connecting }
        errorMessage = nil
        do {
            let client = try await connect(server)
            UserDefaults.standard.set(server.id, forKey: StoreKey.serverID)
            library = LibraryViewModel(client: client)
            albums = AlbumsViewModel(client: client)
            if let scale = LaunchOptions.scale { library?.setScale(scale) }
            let connectHelper = self.connectHelper
            sync = SyncViewModel(serverID: server.id, localLibrary: localLibrary, destination: destination(server),
                                 connectHelper: { try await connectHelper($0, client) },
                                 suggestedHelperAddress: Self.helperAddress(for: server))
            sync?.didAskPlexToScan = { [weak self] in self?.library?.watchForNewItems() }
            viewer.didChangeFavorite = { [weak self] in self?.library?.update($0) }
            phase = .ready
            // The library mustn't wait on the camera-roll scan and helper check, so those run beside it.
            let sync = self.sync
            async let syncReady: Void = sync?.refresh() ?? ()
            await library?.refresh()
            await syncReady
            if let index = LaunchOptions.openPhotoIndex, let library, library.items.indices.contains(index) {
                viewer.present(library.items[index], in: library.items, client: client)
            }
        } catch {
            fail(error)
        }
    }

    func signOut() {
        token = nil
        UserDefaults.standard.removeObject(forKey: StoreKey.serverID)
        viewer.dismiss()
        library = nil
        albums = nil
        sync = nil
        phase = .signedOut
    }

    func dismissError() {
        errorMessage = nil
    }

    /// Tapping the tab you're on jumps back, as in Photos: the Library to its newest photos.
    func selectTab(_ tab: AppTab) {
        if tab == selectedTab, tab == .library { library?.scrollToNewest() }
        selectedTab = tab
    }

    func setSearchQuery(_ query: String) {
        searchQuery = query
    }

    func handle(_ action: KairosAction) async {
        switch action {
        case .refreshLibrary: await library?.refresh()
        case .zoomIn: library?.zoomIn()
        case .zoomOut: library?.zoomOut()
        case .syncNow:
            await sync?.syncNow()
        case .signOut: signOut()
        }
    }

    /// The helper usually runs on the Plex box, on port 7459.
    private static func helperAddress(for server: PlexServer) -> String {
        guard let host = server.preferredConnections.first(where: { $0.isLocal && !$0.isRelay })?.uri.host() else { return "" }
        // plex.direct names encode the LAN address with dashes: 192-168-1-10.<hash>.plex.direct.
        if host.hasSuffix(".plex.direct"), let first = host.split(separator: ".").first {
            return "http://\(first.replacingOccurrences(of: "-", with: ".")):7459"
        }
        return "http://\(host):7459"
    }

    private func loadServers(token: String) async {
        do {
            let servers = try await accountService.servers(token: token)
            let remembered = UserDefaults.standard.string(forKey: StoreKey.serverID)
            if let server = servers.first(where: { $0.id == remembered }) ?? (servers.count == 1 ? servers.first : nil) {
                await choose(server)
            } else {
                phase = .choosingServer(servers)
            }
        } catch {
            fail(error)
        }
    }

    private func fail(_ error: Error) {
        errorMessage = error.localizedDescription
        if phase != .ready { phase = .signedOut }
    }
}

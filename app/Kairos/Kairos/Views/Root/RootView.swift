// Views/Root/RootView.swift
// Kairos
//
// Sign-in until a server is ready, then the tabs (a sidebar on Mac and iPad) with the viewer above them.

import KairosKit
import SwiftUI

struct RootView: View {
    @Environment(AppSession.self) private var session

    var body: some View {
        Group {
            switch session.phase {
            case .ready, .restoring:
                tabs
            case .signedOut, .awaitingPin, .choosingServer, .connecting:
                SignInView()
            }
        }
        .background(Theme.background)
        .overlay {
            if session.viewer.isPresented {
                PhotoViewer()
                    .environment(session.viewer)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.94)), removal: .opacity))
            }
        }
        .animation(.snappy(duration: 0.3), value: session.viewer.isPresented)
        .toastOverlay()
        .task { await session.start() }
    }

    private var tabs: some View {
        @Bindable var session = session
        return TabView(selection: $session.selectedTab) {
            ForEach(AppTab.allCases) { tab in
                Tab(tab.title, systemImage: tab.systemImage, value: tab) {
                    content(for: tab)
                }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .environment(session.viewer)
        #if os(macOS)
        // The lightbox owns the whole window, title bar included.
        .toolbarVisibility(session.viewer.isPresented ? .hidden : .automatic, for: .windowToolbar)
        #endif
    }

    @ViewBuilder
    private func content(for tab: AppTab) -> some View {
        if let library = session.library, let albums = session.albums, let sync = session.sync {
            Group {
                switch tab {
                case .library: NavigationStack { LibraryView() }
                case .albums: AlbumsView()
                case .places: NavigationStack { PlacesView() }
                case .sync: NavigationStack { SyncView() }
                case .settings: NavigationStack { SettingsView() }
                }
            }
            .environment(library)
            .environment(albums)
            .environment(sync)
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.background)
        }
    }
}

#Preview {
    let session = AppSession.mock()
    RootView().environment(session)
}

// Views/Root/RootView.swift
// Kairos
//
// Sign-in until a server is ready, then Photos' tabs (a sidebar on Mac and iPad) with the viewer above them.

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
        TabView(selection: Binding(get: { session.selectedTab }, set: session.selectTab)) {
            Tab(AppTab.library.title, systemImage: AppTab.library.systemImage, value: AppTab.library) {
                content { LibraryView() }
            }
            Tab(AppTab.collections.title, systemImage: AppTab.collections.systemImage, value: AppTab.collections) {
                content { CollectionsView() }
            }
            Tab(AppTab.account.title, systemImage: AppTab.account.systemImage, value: AppTab.account) {
                content { AccountView() }
            }
            Tab(value: AppTab.search, role: .search) {
                content { SearchView() }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        // On the TabView rather than the Search tab, so iOS 26 gives Search its own circle beside the tab bar.
        .searchable(text: Binding(get: { session.searchQuery }, set: session.setSearchQuery), prompt: "Places, months, years")
        .environment(session.viewer)
        #if os(macOS)
        // The lightbox owns the whole window, title bar included.
        .toolbarVisibility(session.viewer.isPresented ? .hidden : .automatic, for: .windowToolbar)
        #endif
    }

    @ViewBuilder
    private func content(@ViewBuilder _ root: () -> some View) -> some View {
        if let library = session.library, let albums = session.albums, let sync = session.sync {
            NavigationStack { root() }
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

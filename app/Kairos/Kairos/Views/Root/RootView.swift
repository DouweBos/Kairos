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
            Tab(AppTab.search.title, systemImage: AppTab.search.systemImage, value: AppTab.search, role: searchRole) {
                content { SearchView() }
                    .searchable(text: Binding(get: { session.searchQuery }, set: session.setSearchQuery), placement: searchPlacement, prompt: "Places, months, years")
            }
        }
        #if os(macOS)
        .tabViewStyle(.sidebarAdaptable)
        #endif
        .environment(session.viewer)
        #if os(macOS)
        // The lightbox owns the whole window, title bar included.
        .toolbarVisibility(session.viewer.isPresented ? .hidden : .automatic, for: .windowToolbar)
        #endif
    }

    /// iOS 27 only floats a `.prominent` tab beside the bar, which is where Photos keeps Search.
    private var searchRole: TabRole {
        #if os(iOS)
        if #available(iOS 27, *) { return .prominent }
        #endif
        return .search
    }

    /// A prominent tab doesn't turn into a field, so on iOS the field stays pinned under the title.
    private var searchPlacement: SearchFieldPlacement {
        #if os(iOS)
        .navigationBarDrawer(displayMode: .always)
        #else
        .automatic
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

// Views/Root/RootView.swift
// Kairos
//
// Sign-in until a server is ready, then the tabs (a sidebar on Mac and iPad).

import KairosKit
import SwiftUI

struct RootView: View {
    @Environment(AppSession.self) private var session

    var body: some View {
        Group {
            switch session.phase {
            case .ready:
                tabs
            case .signedOut, .awaitingPin, .choosingServer, .connecting:
                SignInView()
            }
        }
        .background(Theme.background)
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
    }

    @ViewBuilder
    private func content(for tab: AppTab) -> some View {
        switch tab {
        case .library:
            if let library = session.library { LibraryView().environment(library) }
        case .sync:
            if let sync = session.sync { SyncView().environment(sync) }
        case .settings:
            SettingsView()
        }
    }
}

#Preview {
    let session = AppSession.mock()
    RootView()
        .environment(session)
        .task { await session.choose(MockData.server) }
}

// KairosApp.swift
// Kairos
//
// Application entry point.

import SwiftUI

@main
struct KairosApp: App {
    @State private var session = AppSession.live()
    @AppStorage(KairosPreferences.Key.appearance) private var appearance = AppAppearance.system.rawValue

    var body: some Scene {
        WindowGroup("Kairos") {
            RootView()
                .environment(session)
                .preferredColorScheme((LaunchOptions.appearance ?? AppAppearance(rawValue: appearance))?.colorScheme)
        }
        #if os(macOS)
        .defaultSize(width: 1100, height: 720)
        #endif
        .commands {
            KairosCommands(session: session)
        }
    }
}

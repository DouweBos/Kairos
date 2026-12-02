// KairosApp.swift
// Kairos
//
// Application entry point.

import SwiftUI

@main
struct KairosApp: App {
    @State private var session = AppSession.live()
    #if os(macOS)
    @State private var updater = AppUpdater()
    #endif
    @AppStorage(KairosPreferences.Key.appearance) private var appearance = AppAppearance.system.rawValue

    var body: some Scene {
        WindowGroup("Kairos") {
            RootView()
                .environment(session)
            #if os(macOS)
                .environment(updater)
            #endif
                .preferredColorScheme((LaunchOptions.appearance ?? AppAppearance(rawValue: appearance))?.colorScheme)
        }
        #if os(macOS)
        .defaultSize(width: 1100, height: 720)
        #endif
        .commands {
            KairosCommands(session: session)
            #if os(macOS)
            UpdateCommands(updater: updater)
            #endif
        }

        #if os(macOS)
        Settings {
            SettingsView()
                .environment(session)
                .environment(updater)
        }
        #endif
    }
}

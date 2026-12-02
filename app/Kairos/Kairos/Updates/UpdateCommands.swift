// Updates/UpdateCommands.swift
// Kairos

#if os(macOS)
import SwiftUI

/// Kairos > Check for Updates…, under About.
struct UpdateCommands: Commands {
    let updater: AppUpdater

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button("Check for Updates\u{2026}") { updater.checkForUpdates() }
                .disabled(!updater.canCheckForUpdates)
        }
    }
}
#endif

// Commands/KairosCommands.swift
// Kairos
//
// Menu bar items and their shortcuts.

import SwiftUI

struct KairosCommands: Commands {
    let session: AppSession

    var body: some Commands {
        CommandMenu("Library") {
            Button("Refresh") { Task { await session.handle(.refreshLibrary) } }
                .keyboardShortcut("r")
                .disabled(session.library == nil)
            Button("Sync Now") { Task { await session.handle(.syncNow) } }
                .keyboardShortcut("u", modifiers: [.command, .shift])
                .disabled(session.sync == nil)
            Divider()
            Button("Sign Out") { Task { await session.handle(.signOut) } }
                .disabled(session.phase == .signedOut)
        }
    }
}

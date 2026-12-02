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
            Button("Zoom In") { Task { await session.handle(.zoomIn) } }
                .keyboardShortcut("+")
                .disabled(session.library == nil)
            Button("Zoom Out") { Task { await session.handle(.zoomOut) } }
                .keyboardShortcut("-")
                .disabled(session.library == nil)
            Divider()
            Button("Sign Out") { Task { await session.handle(.signOut) } }
                .disabled(session.phase == .signedOut)
        }
    }
}

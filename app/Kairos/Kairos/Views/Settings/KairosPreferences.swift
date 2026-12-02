// Views/Settings/KairosPreferences.swift
// Kairos
//
// UserDefaults keys and typed accessors for every app preference.

import Foundation

enum KairosPreferences {
    nonisolated enum Key {
        static let appearance = "appearance"
        static let receivesBetaUpdates = "receivesBetaUpdates"
        static let syncOnCellular = "syncOnCellular"
        static let syncVideos = "syncVideos"
    }

    /// Whether Sparkle offers beta builds on top of stable ones.
    nonisolated static var receivesBetaUpdates: Bool {
        UserDefaults.standard.bool(forKey: Key.receivesBetaUpdates)
    }
}

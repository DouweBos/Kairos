// Utilities/LaunchOptions.swift
// Kairos
//
// Dev launch flags (`-KairosMockServer YES`, ...) so agents and UI tests can drive the app headlessly.

import Foundation

enum LaunchOptions {
    private static var defaults: UserDefaults { .standard }

    /// `-KairosMockServer YES` signs in to an in-memory server with fixture photos instead of plex.tv.
    static var usesMockServer: Bool { defaults.bool(forKey: "KairosMockServer") }

    /// `-KairosTab library|sync|settings` opens that tab.
    static var tab: AppTab? { defaults.string(forKey: "KairosTab").flatMap(AppTab.init(rawValue:)) }

    /// `-KairosAction <KairosAction rawValue>` runs an action once the app is signed in.
    static var action: KairosAction? { defaults.string(forKey: "KairosAction").flatMap(KairosAction.init(rawValue:)) }

    /// `-KairosAppearance dark|light` forces an appearance.
    static var appearance: AppAppearance? { defaults.string(forKey: "KairosAppearance").flatMap(AppAppearance.init(rawValue:)) }
}

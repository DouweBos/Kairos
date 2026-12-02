// Utilities/LaunchOptions.swift
// Kairos
//
// Dev launch flags (`-KairosMockServer YES`, ...) so agents and UI tests can drive the app headlessly.

import Foundation

enum LaunchOptions {
    private static var defaults: UserDefaults { .standard }

    /// `-KairosMockServer YES` signs in to an in-memory server with fixture photos instead of plex.tv.
    static var usesMockServer: Bool { defaults.bool(forKey: "KairosMockServer") }

    /// `-KairosSignedOut YES` starts the mock server at sign-in instead of signed in.
    static var startsSignedOut: Bool { defaults.bool(forKey: "KairosSignedOut") }

    /// `-KairosTab library|albums|places|sync|settings` opens that tab.
    static var tab: AppTab? { defaults.string(forKey: "KairosTab").flatMap(AppTab.init(rawValue:)) }

    /// `-KairosAction <KairosAction rawValue>` runs an action once the app is signed in.
    static var action: KairosAction? { defaults.string(forKey: "KairosAction").flatMap(KairosAction.init(rawValue:)) }

    /// `-KairosScale years|months|all` opens the library at that scale.
    static var scale: LibraryViewModel.Scale? { defaults.string(forKey: "KairosScale").flatMap(LibraryViewModel.Scale.init(rawValue:)) }

    /// `-KairosOpenPhoto <index>` opens the viewer on that photo of the timeline once it loads.
    static var openPhotoIndex: Int? { defaults.object(forKey: "KairosOpenPhoto") != nil ? defaults.integer(forKey: "KairosOpenPhoto") : nil }

    /// `-KairosAppearance dark|light` forces an appearance.
    static var appearance: AppAppearance? { defaults.string(forKey: "KairosAppearance").flatMap(AppAppearance.init(rawValue:)) }
}

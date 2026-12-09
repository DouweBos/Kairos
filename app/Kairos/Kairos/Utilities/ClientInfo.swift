// Utilities/ClientInfo.swift
// Kairos

import Foundation
import KairosKit
#if os(iOS)
import UIKit
#endif

extension PlexClientInfo {
    @MainActor static let kairos: PlexClientInfo = {
        let key = "plexClientIdentifier"
        let identifier = UserDefaults.standard.string(forKey: key) ?? UUID().uuidString
        UserDefaults.standard.set(identifier, forKey: key)
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        #if os(macOS)
        let platform = "macOS"
        #else
        let platform = "iOS"
        #endif
        return PlexClientInfo(product: "Kairos", version: version, platform: platform,
                              deviceName: deviceName, clientIdentifier: identifier)
    }()

    // Not ProcessInfo.hostName: it blocks on a DNS lookup, which got the app killed at launch on iOS.
    @MainActor private static var deviceName: String {
        #if os(macOS)
        Host.current().localizedName ?? "Mac"
        #else
        UIDevice.current.name
        #endif
    }
}

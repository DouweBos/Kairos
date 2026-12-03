// Utilities/ClientInfo.swift
// Kairos

import Foundation
import KairosKit

extension PlexClientInfo {
    static let kairos: PlexClientInfo = {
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

    // Upload folders are named after it, so drop the network suffix.
    private static var deviceName: String {
        let host = ProcessInfo.processInfo.hostName
        return host.hasSuffix(".local") ? String(host.dropLast(6)) : host
    }
}

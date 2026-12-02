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
                              deviceName: ProcessInfo.processInfo.hostName, clientIdentifier: identifier)
    }()
}

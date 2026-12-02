// Models/AppTab.swift
// Kairos

import Foundation

enum AppTab: String, CaseIterable, Identifiable {
    case library, sync, settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .library: "Library"
        case .sync: "Uploads"
        case .settings: "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .library: "photo.on.rectangle.angled"
        case .sync: "arrow.up.circle"
        case .settings: "gearshape"
        }
    }
}

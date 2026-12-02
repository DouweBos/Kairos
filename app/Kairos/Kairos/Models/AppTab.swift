// Models/AppTab.swift
// Kairos

import Foundation

enum AppTab: String, CaseIterable, Identifiable {
    case library, albums, places, sync, settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .library: "Library"
        case .albums: "Albums"
        case .places: "Places"
        case .sync: "Uploads"
        case .settings: "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .library: "photo.on.rectangle.angled"
        case .albums: "rectangle.stack"
        case .places: "map"
        case .sync: "icloud.and.arrow.up"
        case .settings: "gearshape"
        }
    }
}

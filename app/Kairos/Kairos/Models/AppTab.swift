// Models/AppTab.swift
// Kairos

import Foundation

/// Photos' tabs, plus Account for backup and settings.
enum AppTab: String, CaseIterable, Identifiable {
    case library, collections, account, search

    var id: String { rawValue }

    var title: String {
        switch self {
        case .library: "Library"
        case .collections: "Collections"
        case .account: "Account"
        case .search: "Search"
        }
    }

    var systemImage: String {
        switch self {
        case .library: "photo.on.rectangle"
        case .collections: "rectangle.stack.fill"
        case .account: "person.crop.circle"
        case .search: "magnifyingglass"
        }
    }
}

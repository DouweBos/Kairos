// Models/AppTab.swift
// Kairos

import Foundation

/// Photos' three tabs. Uploads and Settings sit behind the account button in Collections.
enum AppTab: String, CaseIterable, Identifiable {
    case library, collections, search

    var id: String { rawValue }

    var title: String {
        switch self {
        case .library: "Library"
        case .collections: "Collections"
        case .search: "Search"
        }
    }

    var systemImage: String {
        switch self {
        case .library: "photo.on.rectangle"
        case .collections: "rectangle.stack.fill"
        case .search: "magnifyingglass"
        }
    }
}

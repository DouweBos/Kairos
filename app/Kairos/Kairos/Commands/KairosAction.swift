// Commands/KairosAction.swift
// Kairos
//
// App-wide actions that menus, shortcuts and `-KairosAction` dispatch through `AppSession.handle(_:)`.

import Foundation

enum KairosAction: String, CaseIterable {
    case refreshLibrary
    case zoomIn
    case zoomOut
    case syncNow
    case signOut
}

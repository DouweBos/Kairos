// DesignSystem/Theme.swift
// Kairos
//
// Every color the UI uses. Values live in the asset catalog with light and dark variants.

import SwiftUI

enum Theme {
    static let background = Color(.background)
    static let surface = Color(.surface)
    static let surfaceRaised = Color(.surfaceRaised)
    /// Where a photo will be while it loads: flat gray, as in Photos.
    static let placeholder = Color(.placeholder)
    static let border = Color(.border)
    static let textPrimary = Color(.textPrimary)
    static let textSecondary = Color(.textSecondary)
    static let pillSelected = Color(.pillSelected)
    static let pillSelectedText = Color(.pillSelectedText)
    static let accent = Color.accentColor
    static let success = Color(.success)
    static let warning = Color(.warning)
    static let danger = Color(.danger)
    static let info = Color(.info)
    /// Behind a photo in the viewer: black in both appearances, like a lightbox.
    static let viewerBackground = Color(.viewerBackground)
    static let onPhoto = Color.white
    /// Behind the title over a full-bleed grid, so it reads like Photos' header.
    static let titleScrim = LinearGradient(colors: [background, background.opacity(0)], startPoint: .top, endPoint: .bottom)
    static let photoScrim = LinearGradient(colors: [.clear, viewerBackground.opacity(0.65)], startPoint: .center, endPoint: .bottom)

    static let selectionFill = accent.opacity(0.16)
    static let subtleFill = textSecondary.opacity(0.12)
    static let warningFill = warning.opacity(0.14)
    static let dangerFill = danger.opacity(0.12)
    static let successFill = success.opacity(0.12)
    static let track = textSecondary.opacity(0.2)

    enum Radius {
        static let card: CGFloat = 14
        static let tile: CGFloat = 6
        static let pill: CGFloat = 20
        static let row: CGFloat = 10
    }

    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
    }
}

extension Font {
    static let statValue = Font.system(size: 30, weight: .medium, design: .rounded)
    static let pageTitle = Font.system(size: 22, weight: .semibold, design: .rounded)
    static let heroTitle = Font.system(size: 34, weight: .bold, design: .rounded)
    static let cardTitle = Font.system(size: 20, weight: .semibold, design: .rounded)
    static let rowTitle = Font.system(size: 13, weight: .medium)
    static let sectionLabel = Font.system(size: 12, weight: .semibold)
    static let monoCaption = Font.system(size: 12, weight: .regular, design: .monospaced)
}

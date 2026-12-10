// DesignSystem/PhotosHeader.swift
// Kairos

import SwiftUI

/// Photos' tab header: a large title on the button row that never collapses into a small centered one,
/// and a bold line under it, such as the dates on screen or backup status.
struct PhotosHeader: ViewModifier {
    let title: String
    let subtitle: String?

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(removing: .title)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text(title)
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize()
                }
                .hidingSharedBackground()
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .contentTransition(.numericText())
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20)
                        .padding(.bottom, Theme.Spacing.sm)
                }
            }
        #else
        content
            .navigationTitle(title)
            .navigationSubtitle(subtitle ?? "")
        #endif
    }
}

extension View {
    func photosHeader(_ title: String, subtitle: String? = nil) -> some View {
        modifier(PhotosHeader(title: title, subtitle: subtitle))
    }
}

private extension ToolbarContent {
    /// A title isn't a button, so it goes without the glass that iOS 26 puts behind toolbar items.
    @ToolbarContentBuilder
    func hidingSharedBackground() -> some ToolbarContent {
        if #available(iOS 26, macOS 26, *) {
            sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

#Preview {
    NavigationStack {
        ScrollView { Color.clear.frame(height: 2000) }
            .photosHeader("Library", subtitle: "Aug 9 – Sep 26, 2014")
            .toolbar { ToolbarItem { Button("Filter", systemImage: "line.3.horizontal.decrease") {} } }
    }
}

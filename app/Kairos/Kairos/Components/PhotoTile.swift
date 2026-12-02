// Components/PhotoTile.swift
// Kairos

import KairosKit
import SwiftUI

/// A square thumbnail with the badges Photos shows: duration for videos, a heart for favorites.
struct PhotoTile: View {
    let item: PhotoItem
    let url: URL?
    var showsBadges = true

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { RemoteImage(url: url, seed: item.id) }
            .clipped()
            .overlay(alignment: .bottom) {
                if showsBadges, item.isFavorite || item.duration != nil {
                    badges
                }
            }
            .contentShape(Rectangle())
            .accessibilityLabel(item.title)
            .accessibilityAddTraits(.isButton)
    }

    private var badges: some View {
        HStack(spacing: Theme.Spacing.xs) {
            if item.isFavorite { Image(systemName: "heart.fill") }
            Spacer(minLength: 0)
            if let duration = item.duration {
                Text(Duration.seconds(duration), format: .time(pattern: .minuteSecond))
            }
        }
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(Theme.onPhoto)
        .shadow(color: Theme.viewerBackground.opacity(0.5), radius: 2)
        .padding(.horizontal, 5)
        .padding(.vertical, 4)
        .background(Theme.photoScrim)
    }
}

#Preview {
    HStack(spacing: 2) {
        ForEach(MockData.items.prefix(4)) { PhotoTile(item: $0, url: nil).frame(width: 120) }
    }
    .padding()
}

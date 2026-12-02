// Components/PhotoTile.swift
// Kairos

import KairosKit
import SwiftUI

/// A square thumbnail with a badge for videos and albums.
struct PhotoTile: View {
    let item: PhotoItem
    let url: URL?

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Theme.subtleFill.overlay {
                        Image(systemName: "photo").foregroundStyle(Theme.textSecondary)
                    }
                }
            }
            .clipped()
            .overlay(alignment: .bottomTrailing) {
                if let badge {
                    Image(systemName: badge)
                        .font(.caption)
                        .foregroundStyle(Theme.pillSelectedText)
                        .padding(Theme.Spacing.xs)
                        .background(Theme.pillSelected.opacity(0.6), in: Circle())
                        .padding(Theme.Spacing.xs)
                }
            }
            .accessibilityLabel(item.title)
    }

    private var badge: String? {
        switch item.kind {
        case .photo: nil
        case .clip: "video.fill"
        case .album: "rectangle.stack.fill"
        }
    }
}

#Preview {
    HStack(spacing: 2) {
        ForEach(MockData.items.prefix(3)) { PhotoTile(item: $0, url: nil).frame(width: 120) }
    }
    .padding()
}

// Views/Library/YearsView.swift
// Kairos
//
// A wide card per year: its key photo with a strip of that year's highlights.

import KairosKit
import SwiftUI

struct YearsView: View {
    @Environment(LibraryViewModel.self) private var viewModel

    var body: some View {
        ScrollView {
            LazyVStack(spacing: Theme.Spacing.lg) {
                ForEach(viewModel.years.filter { $0.start != .distantPast }) { year in
                    Button { withAnimation(.snappy) { viewModel.reveal(year.items.first?.takenAt ?? year.start) } } label: {
                        card(for: year)
                    }
                    .buttonStyle(PressableCardStyle())
                }
            }
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
            .padding(Theme.Spacing.lg)
            .padding(.bottom, 80)
        }
        .defaultScrollAnchor(.bottom)
    }

    private func card(for year: PhotoGroup) -> some View {
        let highlights = Array(year.items.filter(\.isFavorite).prefix(3))
        return HStack(spacing: 2) {
            HeroCard(item: year.keyItem, url: year.keyItem.flatMap { viewModel.thumbnailURL(for: $0, size: 1400) },
                     title: year.start.formatted(.dateTime.year()), subtitle: places(in: year), count: year.items.count)
                .frame(maxWidth: .infinity)
            if highlights.count == 3 {
                VStack(spacing: 2) {
                    ForEach(highlights) { item in
                        RemoteImage(url: viewModel.thumbnailURL(for: item), seed: item.id)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .clipped()
                    }
                }
                .frame(width: 140)
                .clipShape(UnevenRoundedRectangle(bottomTrailingRadius: Theme.Radius.card, topTrailingRadius: Theme.Radius.card,
                                                  style: .continuous))
            }
        }
        .frame(height: 300)
    }

    private func places(in year: PhotoGroup) -> String {
        var seen: [String] = []
        for place in year.items.compactMap(\.location?.place) where !seen.contains(place) {
            seen.append(place)
            if seen.count == 2 { break }
        }
        return seen.joined(separator: ", ")
    }
}

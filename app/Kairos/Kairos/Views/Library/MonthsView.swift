// Views/Library/MonthsView.swift
// Kairos
//
// A card per month, led by its key photo, with On This Day on top when there is one.

import KairosKit
import SwiftUI

struct MonthsView: View {
    @Environment(LibraryViewModel.self) private var viewModel
    @Environment(PhotoViewerModel.self) private var viewer

    private let columns = [GridItem(.adaptive(minimum: 260, maximum: 400), spacing: Theme.Spacing.lg)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                if !viewModel.onThisDay.isEmpty { onThisDay }
                LazyVGrid(columns: columns, spacing: Theme.Spacing.lg) {
                    ForEach(viewModel.months.filter { $0.start != .distantPast }) { month in
                        Button { withAnimation(.snappy) { viewModel.reveal(month.start) } } label: {
                            HeroCard(item: month.keyItem, url: month.keyItem.flatMap { viewModel.thumbnailURL(for: $0, size: 1200) },
                                     title: month.start.formatted(.dateTime.month(.wide)),
                                     subtitle: month.start.formatted(.dateTime.year()),
                                     count: month.items.count)
                                .aspectRatio(4 / 3, contentMode: .fit)
                        }
                        .buttonStyle(PressableCardStyle())
                    }
                }
            }
            .padding(Theme.Spacing.lg)
            .padding(.bottom, 80)
        }
        .defaultScrollAnchor(.bottom)
    }

    private var onThisDay: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("On This Day").font(.cardTitle).foregroundStyle(Theme.textPrimary)
            ScrollView(.horizontal) {
                LazyHStack(spacing: Theme.Spacing.md) {
                    ForEach(viewModel.onThisDay) { item in
                        Button { viewer.present(item, in: viewModel.onThisDay, client: viewModel.client) } label: {
                            HeroCard(item: item, url: viewModel.thumbnailURL(for: item, size: 800),
                                     title: item.takenAt.map { yearsAgo($0) } ?? "",
                                     subtitle: item.location?.place ?? "", count: nil, titleFont: .cardTitle)
                                .frame(width: 220, height: 280)
                        }
                        .buttonStyle(PressableCardStyle())
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func yearsAgo(_ date: Date) -> String {
        // Calendar years, so last December 3rd reads "1 Year Ago" all day today.
        let years = Calendar.current.component(.year, from: .now) - Calendar.current.component(.year, from: date)
        return years == 1 ? "1 Year Ago" : "\(years) Years Ago"
    }
}

/// A photo-filled card with its title over a scrim, used by Months, Years and Albums.
struct HeroCard: View {
    let item: PhotoItem?
    let url: URL?
    let title: String
    let subtitle: String
    let count: Int?
    var titleFont: Font = .heroTitle

    var body: some View {
        Color.clear
            .overlay { RemoteImage(url: url, seed: item?.id ?? title, maxPixelSize: 1200) }
            .overlay { Theme.photoScrim }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(titleFont)
                    HStack {
                        Text(subtitle)
                        if let count { Text("·"); Text("\(count.formatted()) items") }
                    }
                    .font(.system(size: 14, weight: .medium))
                    .opacity(0.85)
                }
                .foregroundStyle(Theme.onPhoto)
                .padding(Theme.Spacing.lg)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
            .shadow(color: Theme.viewerBackground.opacity(0.15), radius: 12, y: 6)
    }
}

/// Cards sink slightly under the finger, like Photos.
struct PressableCardStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

// Views/Viewer/ViewerChrome.swift
// Kairos
//
// The viewer's floating controls, laid out as in Photos: back, title and more on top; share, favorite and info below.

import KairosKit
import SwiftUI

struct ViewerTopBar: View {
    @Environment(PhotoViewerModel.self) private var model
    let close: () -> Void

    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            ViewerCircleButton(symbol: "chevron.left", label: "Back", action: close)
            if let item = model.current {
                title(for: item)
                    .frame(maxWidth: .infinity)
            } else {
                Spacer()
            }
            Menu {
                Button(model.showsInfo ? "Hide Info" : "Show Info", systemImage: "info.circle", action: model.toggleInfo)
                if let item = model.current {
                    Button(item.isFavorite ? "Unfavorite" : "Favorite", systemImage: item.isFavorite ? "heart.slash" : "heart") {
                        Task { await model.toggleFavorite() }
                    }
                }
            } label: {
                ViewerCircleLabel(symbol: "ellipsis")
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .accessibilityLabel("More")
        }
        .padding(.horizontal, Theme.Spacing.md)
    }

    /// The place on top with the day and time under it; the day on top when there's no place.
    private func title(for item: PhotoItem) -> some View {
        let date = item.takenAt
        let time = item.takenAtHasTime ? date?.formatted(date: .omitted, time: .shortened) : nil
        let day = date.map(Self.day)
        let headline = item.location?.place ?? day ?? item.title
        let detail = item.location?.place == nil ? time : [day, time].compactMap(\.self).joined(separator: "  ")
        return VStack(spacing: 1) {
            Text(headline).font(.system(size: 17, weight: .semibold))
            if let detail, !detail.isEmpty {
                Text(detail).font(.system(size: 13, weight: .medium))
            }
        }
        .lineLimit(1)
        .foregroundStyle(Theme.onPhoto)
        .padding(.horizontal, Theme.Spacing.lg)
        .frame(maxWidth: .infinity)
        .frame(height: 52)
        .glassSurface(in: Capsule())
    }

    /// "December 1", with the year only when it isn't this one.
    private static func day(_ date: Date) -> String {
        let sameYear = Calendar.current.isDate(date, equalTo: .now, toGranularity: .year)
        return sameYear ? date.formatted(.dateTime.month(.wide).day()) : date.formatted(.dateTime.month(.wide).day().year())
    }
}

struct ViewerToolbar: View {
    @Environment(PhotoViewerModel.self) private var model

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                Button { Task { await model.toggleFavorite() } } label: {
                    toolbarSymbol(model.current?.isFavorite == true ? "heart.fill" : "heart")
                }
                .accessibilityLabel(model.current?.isFavorite == true ? "Unfavorite" : "Favorite")
                Button(action: model.toggleInfo) { toolbarSymbol(model.showsInfo ? "info.circle.fill" : "info.circle") }
                    .accessibilityLabel(model.showsInfo ? "Hide Info" : "Show Info")
            }
            .buttonStyle(.plain)
            .padding(.horizontal, Theme.Spacing.sm)
            .glassSurface(in: Capsule())
            HStack {
                share
                Spacer()
            }
        }
        .padding(.horizontal, Theme.Spacing.xl)
    }

    @ViewBuilder
    private var share: some View {
        if let image = model.currentImage, let item = model.current {
            let photo = Image(decorative: image, scale: 1)
            ShareLink(item: photo, preview: SharePreview(item.title, image: photo)) {
                ViewerCircleLabel(symbol: "square.and.arrow.up", size: 56)
            }
            .buttonStyle(.plain)
        } else {
            ViewerCircleLabel(symbol: "square.and.arrow.up", size: 56).opacity(0.5)
        }
    }

    private func toolbarSymbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 22, weight: .regular))
            .foregroundStyle(Theme.onPhoto)
            .frame(width: 64, height: 56)
            .contentShape(Rectangle())
    }
}

struct ViewerCircleButton: View {
    let symbol: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) { ViewerCircleLabel(symbol: symbol) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
    }
}

struct ViewerCircleLabel: View {
    let symbol: String
    var size: CGFloat = 52

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.38, weight: .semibold))
            .foregroundStyle(Theme.onPhoto)
            .frame(width: size, height: size)
            .glassSurface(in: Circle())
            .contentShape(Circle())
    }
}

#Preview {
    let model = PhotoViewerModel()
    VStack {
        ViewerTopBar {}
        Spacer()
        ViewerToolbar()
    }
    .environment(model)
    .background(Theme.viewerBackground)
    .onAppear { model.present(MockData.items[1], in: MockData.items, client: MockPlexServerClient()) }
}

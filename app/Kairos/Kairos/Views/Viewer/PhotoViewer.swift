// Views/Viewer/PhotoViewer.swift
// Kairos
//
// The full-screen lightbox: swipe between photos, swipe down to close, tap to hide the chrome.

import KairosKit
import SwiftUI

struct PhotoViewer: View {
    @Environment(PhotoViewerModel.self) private var model
    @State private var showsChrome = true
    @State private var dismissDrag: CGFloat = 0
    @FocusState private var isFocused: Bool

    private var dismissProgress: CGFloat { min(abs(dismissDrag) / 300, 1) }

    var body: some View {
        ZStack {
            Theme.viewerBackground
                .opacity(1 - dismissProgress * 0.8)
                .ignoresSafeArea()
            pager
                .offset(y: dismissDrag)
                .scaleEffect(1 - dismissProgress * 0.25)
        }
        .overlay(alignment: .top) { if showsChrome { topBar.transition(.move(edge: .top).combined(with: .opacity)) } }
        .overlay(alignment: .bottom) { if showsChrome { bottomBar.transition(.move(edge: .bottom).combined(with: .opacity)) } }
        .animation(.snappy(duration: 0.25), value: showsChrome)
        .animation(.snappy(duration: 0.3), value: model.showsInfo)
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onAppear { isFocused = true }
        .onKeyPress(.leftArrow) { model.step(-1); return .handled }
        .onKeyPress(.rightArrow) { model.step(1); return .handled }
        .onKeyPress(.escape) { model.dismiss(); return .handled }
        .onKeyPress(.space) { model.toggleInfo(); return .handled }
        #if os(iOS)
        .statusBarHidden(!showsChrome)
        .persistentSystemOverlays(showsChrome ? .automatic : .hidden)
        #endif
    }

    private var pager: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(model.items) { item in
                    ZoomablePhoto(item: item, url: model.imageURL(for: item), onZoomChange: model.setZoomed)
                        .containerRelativeFrame([.horizontal, .vertical])
                        .onTapGesture { showsChrome.toggle() }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: Binding(get: { model.currentID }, set: model.show))
        .scrollIndicators(.hidden)
        .scrollDisabled(model.isZoomed)
        .ignoresSafeArea()
        .simultaneousGesture(model.isZoomed ? nil : dismissGesture)
    }

    private var dismissGesture: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { value in
                // Only a mostly vertical drag closes; horizontal ones page.
                guard abs(value.translation.height) > abs(value.translation.width) * 1.5 else { return }
                dismissDrag = value.translation.height
            }
            .onEnded { value in
                if abs(value.predictedEndTranslation.height) > 220 {
                    withAnimation(.snappy(duration: 0.25)) { model.dismiss() }
                }
                withAnimation(.spring(duration: 0.3)) { dismissDrag = 0 }
            }
    }

    private var topBar: some View {
        HStack(spacing: Theme.Spacing.md) {
            chromeButton("xmark", label: "Close") { withAnimation(.snappy(duration: 0.25)) { model.dismiss() } }
            Spacer()
            if let item = model.current {
                VStack(spacing: 1) {
                    if let date = item.takenAt {
                        Text(date, format: .dateTime.day().month(.wide).year()).font(.system(size: 14, weight: .semibold))
                        if let detail = item.location?.place ?? (item.takenAtHasTime ? date.formatted(date: .omitted, time: .shortened) : nil) {
                            Text(detail)
                                .font(.system(size: 12))
                                .opacity(0.8)
                        }
                    }
                }
                .foregroundStyle(Theme.onPhoto)
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.vertical, 6)
                .glassSurface(in: Capsule())
            }
            Spacer()
            if model.current?.isFavorite == true {
                Image(systemName: "heart.fill")
                    .foregroundStyle(Theme.onPhoto)
                    .frame(width: 36, height: 36)
                    .glassSurface(in: Circle())
                    .accessibilityLabel("Favorite")
            }
            chromeButton(model.showsInfo ? "info.circle.fill" : "info.circle", label: "Info", action: model.toggleInfo)
        }
        .padding(Theme.Spacing.md)
        .opacity(1 - dismissProgress)
    }

    private var bottomBar: some View {
        VStack(spacing: Theme.Spacing.md) {
            if model.showsInfo, let item = model.current {
                ViewerInfoPanel(item: item)
                    .padding(.horizontal, Theme.Spacing.md)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            Filmstrip(items: model.items, currentID: model.currentID, thumbnailURL: model.thumbnailURL(for:), select: model.show)
                .padding(.vertical, 4)
                .clipShape(Capsule())
                .glassSurface(in: Capsule())
                .frame(maxWidth: 720)
                .padding(.horizontal, Theme.Spacing.md)
        }
        .padding(.bottom, Theme.Spacing.md)
        .opacity(1 - dismissProgress)
    }

    private func chromeButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.onPhoto)
                .frame(width: 36, height: 36)
                .glassSurface(in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

#Preview {
    let model = PhotoViewerModel()
    PhotoViewer()
        .environment(model)
        .onAppear { model.present(MockData.items[1], in: MockData.items, client: MockPlexServerClient()) }
}

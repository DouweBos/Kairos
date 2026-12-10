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
        GeometryReader { proxy in
            let photoHeight = { (item: PhotoItem?) in
                min(proxy.size.width / max(item?.aspectRatio ?? 1, 0.1), proxy.size.height * 0.55)
            }
            ZStack(alignment: .top) {
                Theme.viewerBackground
                    .opacity(1 - dismissProgress * 0.8)
                pager(photoHeight: photoHeight)
                    .offset(y: dismissDrag)
                    .scaleEffect(1 - dismissProgress * 0.25)
                if model.showsInfo, let item = model.current {
                    ScrollView {
                        ViewerInfoPanel(item: item, details: model.details)
                            .padding(.horizontal, Theme.Spacing.lg)
                            .padding(.bottom, 140)
                    }
                    .scrollIndicators(.hidden)
                    .padding(.top, photoHeight(item) + Theme.Spacing.lg)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .ignoresSafeArea()
        .overlay(alignment: .top) {
            if showsChrome, !model.showsInfo {
                ViewerTopBar { withAnimation(.snappy(duration: 0.25)) { model.dismiss() } }
                    .opacity(1 - dismissProgress)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay(alignment: .bottom) {
            if showsChrome { bottomBar.transition(.move(edge: .bottom).combined(with: .opacity)) }
        }
        .animation(.snappy(duration: 0.25), value: showsChrome)
        .animation(.spring(duration: 0.4, bounce: 0.1), value: model.showsInfo)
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

    /// With info showing, each photo moves up into the top of the screen and the details take the rest.
    private func pager(photoHeight: @escaping (PhotoItem?) -> CGFloat) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(model.items) { item in
                    ZoomablePhoto(item: item, url: model.imageURL(for: item), onZoomChange: model.setZoomed)
                        .frame(height: model.showsInfo ? photoHeight(item) : nil)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .containerRelativeFrame([.horizontal, .vertical])
                        .onTapGesture { if model.showsInfo { model.hideInfo() } else { showsChrome.toggle() } }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: Binding(get: { model.currentID }, set: model.show))
        .scrollIndicators(.hidden)
        .scrollDisabled(model.isZoomed)
        .simultaneousGesture(model.isZoomed ? nil : verticalGesture)
    }

    /// Up shows the details and down hides them, as in Photos; down without them closes the viewer.
    private var verticalGesture: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { value in
                // Only a mostly vertical drag counts; horizontal ones page.
                guard !model.showsInfo, abs(value.translation.height) > abs(value.translation.width) * 1.5,
                      value.translation.height > 0 else { return }
                dismissDrag = value.translation.height
            }
            .onEnded { value in
                let vertical = abs(value.translation.height) > abs(value.translation.width) * 1.5
                let predicted = value.predictedEndTranslation.height
                if vertical, model.showsInfo, predicted > 80 {
                    model.hideInfo()
                } else if vertical, !model.showsInfo, predicted < -80 {
                    showsChrome = true
                    model.showInfo()
                } else if dismissDrag > 0, predicted > 220 {
                    withAnimation(.snappy(duration: 0.25)) { model.dismiss() }
                }
                withAnimation(.spring(duration: 0.3)) { dismissDrag = 0 }
            }
    }

    private var bottomBar: some View {
        VStack(spacing: Theme.Spacing.md) {
            if !model.showsInfo {
                Filmstrip(items: model.items, currentID: model.currentID, thumbnailURL: model.thumbnailURL(for:), select: model.show)
                    .frame(maxWidth: 720)
                    .transition(.opacity)
            }
            ViewerToolbar()
        }
        .padding(.bottom, Theme.Spacing.sm)
        .opacity(1 - dismissProgress)
    }
}

#Preview {
    let model = PhotoViewerModel()
    PhotoViewer()
        .environment(model)
        .onAppear { model.present(MockData.items[1], in: MockData.items, client: MockPlexServerClient()) }
}

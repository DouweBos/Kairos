// Views/Library/LibraryView.swift
// Kairos
//
// The Library tab: the timeline at the chosen scale under a clear bar, with Photos' sort and filter menu.

import KairosKit
import SwiftUI

struct LibraryView: View {
    @Environment(LibraryViewModel.self) private var viewModel

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .overlay(alignment: .top) {
                // The grid runs under the bar; a fade behind the title keeps it legible, as in Photos.
                Theme.titleScrim
                    .frame(height: 140)
                    .ignoresSafeArea(edges: .top)
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .top) {
                if let error = viewModel.errorMessage {
                    Banner(symbol: "exclamationmark.triangle.fill", message: error, tone: .negative,
                           onDismiss: viewModel.dismissError)
                        .padding(Theme.Spacing.md)
                }
            }
            .animation(.snappy(duration: 0.3), value: viewModel.scale)
            .navigationTitle("Library")
            .modifier(NavigationSubtitle(text: viewModel.scale == .all ? viewModel.visibleDates : nil))
            #if os(iOS)
            .toolbarTitleDisplayMode(.inlineLarge)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            #endif
            .toolbar {
                ToolbarItem { LibraryOptionsMenu() }
                #if os(macOS)
                ToolbarItem {
                    Button { Task { await viewModel.refresh() } } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                }
                #endif
            }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.items.isEmpty {
            if viewModel.isLoading {
                ProgressView()
            } else {
                EmptyStateView(systemImage: "photo.on.rectangle", title: "No Photos",
                               subtitle: viewModel.libraries.isEmpty ? "This server has no photo libraries." : "This library is empty.")
            }
        } else {
            switch viewModel.scale {
            case .years: YearsView().transition(.opacity)
            case .months: MonthsView().transition(.opacity)
            case .all: AllPhotosView().transition(.opacity)
            }
        }
    }
}

/// Sort, filter and view options, laid out like the menu behind Photos' filter button.
private struct LibraryOptionsMenu: View {
    @Environment(LibraryViewModel.self) private var viewModel

    var body: some View {
        Menu {
            Picker("Sort", selection: Binding(get: { viewModel.sortOrder }, set: viewModel.setSortOrder)) {
                ForEach(LibraryViewModel.SortOrder.allCases) { Label($0.title, systemImage: $0.systemImage).tag($0) }
            }
            .pickerStyle(.palette)
            Section("Filter:") {
                Picker("Filter", selection: filter) {
                    ForEach([LibraryViewModel.Filter.all, .favorites]) { Label($0.title, systemImage: $0.systemImage).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                Menu {
                    Picker("Media Types", selection: filter) {
                        Label(LibraryViewModel.Filter.photos.title, systemImage: LibraryViewModel.Filter.photos.systemImage)
                            .tag(LibraryViewModel.Filter.photos)
                        if viewModel.hasVideos {
                            Label(LibraryViewModel.Filter.videos.title, systemImage: LibraryViewModel.Filter.videos.systemImage)
                                .tag(LibraryViewModel.Filter.videos)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } label: {
                    Label("Media Types", systemImage: "photo.on.rectangle")
                }
            }
            Section {
                Menu("View Options") {
                    Picker("Show", selection: Binding(get: { viewModel.scale }, set: viewModel.setScale)) {
                        ForEach(LibraryViewModel.Scale.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.inline)
                    if viewModel.libraries.count > 1 {
                        Picker("Library", selection: Binding(get: { viewModel.selectedLibrary },
                                                             set: { library in Task { if let library { await viewModel.select(library) } } })) {
                            ForEach(viewModel.libraries) { Text($0.title).tag(Optional($0)) }
                        }
                    }
                }
            }
        } label: {
            Label("Sort and Filter", systemImage: viewModel.filter == .all
                  ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill")
        }
    }

    private var filter: Binding<LibraryViewModel.Filter> {
        Binding(get: { viewModel.filter }, set: viewModel.setFilter)
    }
}

/// Photos' date range under the title; the API arrived with iOS 26.
struct NavigationSubtitle: ViewModifier {
    let text: String?

    func body(content: Content) -> some View {
        if #available(iOS 26, macOS 26, *) {
            content.navigationSubtitle(text ?? "")
        } else {
            content
        }
    }
}

#Preview {
    let viewModel = LibraryViewModel(client: MockPlexServerClient())
    NavigationStack { LibraryView() }
        .environment(viewModel)
        .environment(PhotoViewerModel())
        .task { await viewModel.refresh() }
}

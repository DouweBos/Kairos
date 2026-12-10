// Views/Library/LibraryView.swift
// Kairos
//
// The timeline at the chosen scale, with the Years · Months · All Photos switch floating over it.

import KairosKit
import SwiftUI

struct LibraryView: View {
    @Environment(LibraryViewModel.self) private var viewModel

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .overlay(alignment: .top) {
                if let error = viewModel.errorMessage {
                    Banner(symbol: "exclamationmark.triangle.fill", message: error, tone: .negative,
                           onDismiss: viewModel.dismissError)
                        .padding(Theme.Spacing.md)
                }
            }
            .overlay(alignment: .bottom) {
                if !viewModel.items.isEmpty {
                    ScalePicker(options: LibraryViewModel.Scale.allCases.map { ($0, $0.title) },
                                selection: Binding(get: { viewModel.scale }, set: viewModel.setScale))
                        .padding(.bottom, Theme.Spacing.lg)
                }
            }
            .animation(.snappy(duration: 0.3), value: viewModel.scale)
            .navigationTitle(viewModel.selectedLibrary?.title ?? "Library")
            #if os(iOS)
            // Photos runs the grid under a clear bar with no title.
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .toolbar(removing: .title)
            #endif
            .toolbar {
                if viewModel.libraries.count > 1 {
                    ToolbarItem {
                        Menu {
                            Picker("Library", selection: Binding(get: { viewModel.selectedLibrary },
                                                                 set: { library in Task { if let library { await viewModel.select(library) } } })) {
                                ForEach(viewModel.libraries) { Text($0.title).tag(Optional($0)) }
                            }
                        } label: {
                            Label("Library", systemImage: "photo.stack")
                        }
                    }
                }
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

#Preview {
    let viewModel = LibraryViewModel(client: MockPlexServerClient())
    LibraryView()
        .environment(viewModel)
        .environment(PhotoViewerModel())
        .task { await viewModel.refresh() }
}

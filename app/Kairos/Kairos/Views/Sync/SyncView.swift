// Views/Sync/SyncView.swift
// Kairos
//
// Camera upload status: what's waiting, what's done, and Sync Now.

import KairosKit
import SwiftUI

struct SyncView: View {
    @Environment(SyncViewModel.self) private var viewModel

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.md) {
                if let error = viewModel.errorMessage {
                    Banner(symbol: "exclamationmark.triangle.fill", message: error, tone: .negative,
                           onDismiss: viewModel.dismissError)
                }
                if viewModel.isAuthorized {
                    stats
                    options
                } else {
                    EmptyStateView(systemImage: "photo.badge.plus", title: "Allow Photo Access",
                                   subtitle: "Kairos needs access to your photo library to upload it to Plex.",
                                   actionTitle: "Allow Access") { Task { await viewModel.requestAccess() } }
                        .card()
                }
            }
            .padding(Theme.Spacing.lg)
        }
        .background(Theme.background)
        .navigationTitle("Camera Upload")
        .toolbar {
            ToolbarItem {
                Button { Task { await viewModel.syncNow() } } label: {
                    Label("Sync Now", systemImage: "arrow.up.circle")
                }
                .disabled(!viewModel.isAuthorized || viewModel.isSyncing)
            }
        }
        .task { await viewModel.refresh() }
    }

    private var stats: some View {
        HStack(spacing: Theme.Spacing.md) {
            stat(value: viewModel.pending.count, label: "Waiting", symbol: "clock")
            stat(value: viewModel.uploadedCount, label: "Uploaded", symbol: "checkmark.circle")
        }
        .overlay(alignment: .bottom) {
            if let progress = viewModel.progress {
                ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1)))
                    .padding(.horizontal, Theme.Spacing.lg)
                    .padding(.bottom, Theme.Spacing.sm)
            }
        }
    }

    private func stat(value: Int, label: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Label(label, systemImage: symbol).font(.sectionLabel).foregroundStyle(Theme.textSecondary)
            Text(value, format: .number).font(.statValue).foregroundStyle(Theme.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var options: some View {
        Toggle("Include videos", isOn: Binding(
            get: { viewModel.includesVideos },
            set: { value in Task { await viewModel.setIncludesVideos(value) } }
        ))
        .foregroundStyle(Theme.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

#Preview {
    SyncView()
        .environment(SyncViewModel(serverID: MockData.server.id, localLibrary: MockLocalPhotoLibrary(),
                                   destination: MockCameraUploadDestination()))
}

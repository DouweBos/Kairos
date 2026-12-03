// Views/Sync/SyncView.swift
// Kairos
//
// Camera upload: how much of the camera roll is safe on the server, what's next, and Back Up Now.

import KairosKit
import SwiftUI

struct SyncView: View {
    @Environment(SyncViewModel.self) private var viewModel

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.lg) {
                if let error = viewModel.errorMessage {
                    Banner(symbol: "exclamationmark.triangle.fill", message: error, tone: .negative, onDismiss: viewModel.dismissError)
                }
                if !viewModel.canUpload { HelperSetupCard() }
                if viewModel.isAuthorized {
                    BackupRing(fraction: viewModel.backedUpFraction, isSyncing: viewModel.isSyncing,
                               uploaded: viewModel.uploadedCount, pending: viewModel.pending.count, progress: viewModel.progress)
                        .overlay(alignment: .bottom) {
                            if !viewModel.pending.isEmpty, viewModel.canUpload {
                                Button { Task { await viewModel.syncNow() } } label: {
                                    Label(viewModel.isSyncing ? "Backing Up\u{2026}" : "Back Up Now", systemImage: "icloud.and.arrow.up")
                                        .font(.system(size: 14, weight: .semibold))
                                        .padding(.horizontal, Theme.Spacing.sm)
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.large)
                                .disabled(viewModel.isSyncing)
                                .offset(y: 56)
                            }
                        }
                        .padding(.bottom, viewModel.pending.isEmpty || !viewModel.canUpload ? 0 : 64)
                        .card(padding: Theme.Spacing.xl)
                    if !viewModel.pending.isEmpty { upNext }
                    options
                    if let helper = viewModel.helperURL, viewModel.canUpload { connectedHelper(helper) }
                } else {
                    EmptyStateView(systemImage: "photo.badge.plus", title: "Allow Photo Access",
                                   subtitle: "Kairos needs access to your photo library to back it up to Plex.",
                                   actionTitle: "Allow Access") { Task { await viewModel.requestAccess() } }
                        .card()
                }
            }
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .padding(Theme.Spacing.lg)
        }
        .background(Theme.background)
        .navigationTitle("Uploads")
        .toolbar {
            ToolbarItem {
                Button { Task { await viewModel.syncNow() } } label: {
                    Label("Back Up Now", systemImage: "arrow.up.circle")
                }
                .disabled(!viewModel.isAuthorized || viewModel.isSyncing || viewModel.pending.isEmpty)
            }
        }
        .task { await viewModel.refresh() }
    }

    private var upNext: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack {
                Text("Up Next").font(.sectionLabel).foregroundStyle(Theme.textSecondary)
                Spacer()
                Text("\(viewModel.pending.count.formatted()) items").font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
            }
            ScrollView(.horizontal) {
                LazyHStack(spacing: 4) {
                    ForEach(viewModel.pending.prefix(40)) { asset in
                        LocalThumbnail(asset: asset)
                            .frame(width: 64, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .card()
    }

    private func connectedHelper(_ url: URL) -> some View {
        HStack(spacing: Theme.Spacing.md) {
            Image(systemName: "server.rack").foregroundStyle(Theme.success)
            VStack(alignment: .leading, spacing: 0) {
                Text("Kairos Helper").font(.rowTitle).foregroundStyle(Theme.textPrimary)
                Text(url.host() ?? url.absoluteString).font(.monoCaption).foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            Button("Disconnect", role: .destructive, action: viewModel.disconnectHelper).controlSize(.small)
        }
        .card()
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Toggle(isOn: Binding(get: { viewModel.includesVideos }, set: { value in Task { await viewModel.setIncludesVideos(value) } })) {
                Label("Include Videos", systemImage: "video")
            }
        }
        .toggleStyle(.switch)
        .foregroundStyle(Theme.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

private struct LocalThumbnail: View {
    let asset: LocalAsset
    @Environment(SyncViewModel.self) private var viewModel
    @State private var image: CGImage?

    var body: some View {
        ZStack {
            if let image {
                Image(decorative: image, scale: 1).resizable().scaledToFill()
            } else {
                GeneratedArtwork(seed: asset.id)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if asset.kind == .video {
                Image(systemName: "video.fill").font(.system(size: 9)).foregroundStyle(Theme.onPhoto).padding(4)
            }
        }
        .task(id: asset.id) { image = await viewModel.thumbnail(for: asset) }
    }
}

/// The backed-up share as a ring, with the counts in the middle.
private struct BackupRing: View {
    let fraction: Double
    let isSyncing: Bool
    let uploaded: Int
    let pending: Int
    let progress: (done: Int, total: Int)?

    var body: some View {
        VStack(spacing: Theme.Spacing.lg) {
            ZStack {
                Circle().stroke(Theme.track, lineWidth: 14)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(AngularGradient(colors: [Theme.accent.opacity(0.6), Theme.accent], center: .center),
                            style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.smooth(duration: 0.6), value: fraction)
                VStack(spacing: 2) {
                    Text(fraction, format: .percent.precision(.fractionLength(0)))
                        .font(.statValue)
                        .contentTransition(.numericText())
                        .foregroundStyle(Theme.textPrimary)
                    Text(pending == 0 ? "Backed Up" : "Waiting").font(.sectionLabel).foregroundStyle(Theme.textSecondary)
                }
            }
            .frame(width: 180, height: 180)
            Text(status)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .contentTransition(.numericText())
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .animation(.smooth, value: uploaded)
    }

    private var status: String {
        if isSyncing, let progress { return "Uploading \(progress.done + 1) of \(progress.total)\u{2026}" }
        if pending == 0 { return "All \(uploaded.formatted()) photos and videos are on your server." }
        return "\(uploaded.formatted()) on your server · \(pending.formatted()) waiting"
    }
}

#Preview {
    SyncView()
        .environment(SyncViewModel(serverID: MockData.server.id, localLibrary: MockLocalPhotoLibrary(),
                                   destination: MockCameraUploadDestination()))
}

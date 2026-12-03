// Views/Sync/HelperSetupCard.swift
// Kairos

import SwiftUI

/// Plex Media Server takes no uploads, so backups go through the Kairos Helper container; this connects to it.
struct HelperSetupCard: View {
    @Environment(SyncViewModel.self) private var viewModel
    @State private var address = ""

    private static let guide = URL(string: "https://github.com/DouweBos/Kairos/tree/main/helper#unraid")!

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            HStack(spacing: Theme.Spacing.sm) {
                Image(systemName: "shippingbox")
                    .font(.system(size: 18))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 36, height: 36)
                    .background(Theme.selectionFill, in: Circle())
                Text("Connect the Kairos Helper").font(.cardTitle).foregroundStyle(Theme.textPrimary)
            }
            Text("Plex can't receive uploads on its own. Run the free Kairos Helper container next to your server "
                 + "(Unraid, Docker or Compose) and Kairos files your photos straight into your Plex photo library.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Theme.Spacing.sm) {
                TextField("http://192.168.1.10:7459", text: $address)
                    .textFieldStyle(.roundedBorder)
                    .font(.monoCaption)
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                    #endif
                    .onSubmit(connect)
                Button(action: connect) {
                    if viewModel.isConnecting { ProgressView().controlSize(.small) } else { Text("Connect") }
                }
                .buttonStyle(.borderedProminent)
                .disabled(address.isEmpty || viewModel.isConnecting)
            }
            Link(destination: Self.guide) {
                Label("How to set up the helper", systemImage: "book")
                    .font(.system(size: 12, weight: .medium))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .onAppear { if address.isEmpty { address = viewModel.suggestedHelperAddress } }
    }

    private func connect() {
        Task { await viewModel.connect(to: address) }
    }
}

#Preview {
    HelperSetupCard()
        .environment(SyncViewModel(serverID: "s", localLibrary: MockLocalPhotoLibrary(), destination: nil,
                                   suggestedHelperAddress: "http://192.168.1.10:7459"))
        .padding()
        .background(Theme.background)
}

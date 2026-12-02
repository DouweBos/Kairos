// Views/SignIn/SignInView.swift
// Kairos
//
// plex.tv PIN sign-in, then picking a server.

import KairosKit
import SwiftUI

struct SignInView: View {
    @Environment(AppSession.self) private var session
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: Theme.Spacing.lg) {
            if let error = session.errorMessage {
                Banner(symbol: "exclamationmark.triangle.fill", message: error, tone: .negative,
                       onDismiss: session.dismissError)
            }
            content
                .frame(maxWidth: 420)
                .card(padding: Theme.Spacing.xl)
        }
        .padding(Theme.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
    }

    @ViewBuilder
    private var content: some View {
        switch session.phase {
        case .signedOut, .ready:
            EmptyStateView(systemImage: "photo.stack", title: "Sign in to Plex",
                           subtitle: "Browse your Plex photo libraries and back up your camera roll to your server.",
                           actionTitle: "Sign In", action: session.signIn)
        case .awaitingPin(let pin):
            VStack(spacing: Theme.Spacing.md) {
                Text("Enter this code at plex.tv/link").font(.rowTitle).foregroundStyle(Theme.textSecondary)
                Text(pin.code)
                    .font(.system(size: 40, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.textPrimary)
                    .textSelection(.enabled)
                HStack {
                    Button("Cancel", action: session.cancelSignIn)
                    Button("Open plex.tv/link") { openURL(PlexAccountService.linkURL) }
                        .buttonStyle(.borderedProminent)
                }
                ProgressView().controlSize(.small)
            }
        case .choosingServer(let servers):
            serverList(servers)
        case .connecting:
            ProgressView("Connecting\u{2026}")
        }
    }

    private func serverList(_ servers: [PlexServer]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Choose a server").font(.pageTitle).foregroundStyle(Theme.textPrimary)
            if servers.isEmpty {
                Text("This account has no servers.").foregroundStyle(Theme.textSecondary)
            }
            ForEach(servers) { server in
                Button {
                    Task { await session.choose(server) }
                } label: {
                    Label(server.name, systemImage: "server.rack")
                        .font(.rowTitle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Theme.Spacing.sm)
                        .background(Theme.subtleFill, in: RoundedRectangle(cornerRadius: Theme.Radius.row))
                }
                .buttonStyle(.plain)
            }
            Button("Sign Out", action: session.signOut).padding(.top, Theme.Spacing.sm)
        }
    }
}

#Preview {
    SignInView().environment(AppSession.mock())
}

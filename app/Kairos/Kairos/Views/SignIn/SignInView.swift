// Views/SignIn/SignInView.swift
// Kairos
//
// plex.tv PIN sign-in, then picking a server, on a glass card over a drifting mosaic.

import KairosKit
import SwiftUI

struct SignInView: View {
    @Environment(AppSession.self) private var session
    @Environment(\.openURL) private var openURL

    var body: some View {
        ZStack {
            DriftingMosaic()
                .overlay(Theme.background.opacity(0.55))
                .blur(radius: 2)
                .ignoresSafeArea()
            VStack(spacing: Theme.Spacing.lg) {
                if let error = session.errorMessage {
                    Banner(symbol: "exclamationmark.triangle.fill", message: error, tone: .negative, onDismiss: session.dismissError)
                        .frame(maxWidth: 420)
                }
                content
                    .padding(Theme.Spacing.xl)
                    .frame(maxWidth: 420)
                    .glassSurface(in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .shadow(color: Theme.viewerBackground.opacity(0.25), radius: 30, y: 12)
            }
            .padding(Theme.Spacing.xl)
            .animation(.snappy(duration: 0.35), value: session.phase)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch session.phase {
        case .signedOut, .restoring, .ready:
            welcome
        case .awaitingPin(let pin):
            pinEntry(pin)
        case .choosingServer(let servers):
            serverList(servers)
        case .connecting:
            VStack(spacing: Theme.Spacing.md) {
                ProgressView()
                Text("Connecting\u{2026}").font(.rowTitle).foregroundStyle(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var welcome: some View {
        VStack(spacing: Theme.Spacing.md) {
            Image(systemName: "camera.aperture")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(Theme.accent)
                .symbolEffect(.pulse, options: .repeating)
            Text("Kairos").font(.system(size: 40, weight: .bold, design: .rounded)).foregroundStyle(Theme.textPrimary)
            Text("Every moment from your Plex server, beautifully browsable. Your camera roll, safely backed up.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            Button(action: session.signIn) {
                Text("Sign In with Plex")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.top, Theme.Spacing.sm)
        }
    }

    private func pinEntry(_ pin: PlexPin) -> some View {
        VStack(spacing: Theme.Spacing.lg) {
            Text("Link this device").font(.cardTitle).foregroundStyle(Theme.textPrimary)
            Text("Go to plex.tv/link and enter").font(.system(size: 14)).foregroundStyle(Theme.textSecondary)
            HStack(spacing: Theme.Spacing.sm) {
                ForEach(Array(pin.code.enumerated()), id: \.offset) { _, character in
                    Text(String(character))
                        .font(.system(size: 30, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 52, height: 64)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.border))
                }
            }
            .textSelection(.enabled)
            HStack(spacing: Theme.Spacing.sm) {
                ProgressView().controlSize(.small)
                Text("Waiting for plex.tv\u{2026}").font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
            }
            HStack {
                Button("Cancel", action: session.cancelSignIn).controlSize(.large)
                Button("Open plex.tv/link") { openURL(PlexAccountService.linkURL) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
        }
    }

    private func serverList(_ servers: [PlexServer]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Choose a server").font(.cardTitle).foregroundStyle(Theme.textPrimary)
            if servers.isEmpty {
                Text("This account has no servers.").foregroundStyle(Theme.textSecondary)
            }
            ForEach(servers) { server in
                Button {
                    Task { await session.choose(server) }
                } label: {
                    HStack {
                        Image(systemName: "server.rack").foregroundStyle(Theme.accent)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(server.name).font(.rowTitle)
                            Text(server.owned ? "Your server" : "Shared with you").font(.system(size: 11)).foregroundStyle(Theme.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Theme.textSecondary)
                    }
                    .foregroundStyle(Theme.textPrimary)
                    .padding(Theme.Spacing.md)
                    .background(Theme.subtleFill, in: RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableCardStyle())
            }
            Button("Sign Out", action: session.signOut).padding(.top, Theme.Spacing.sm)
        }
    }
}

#Preview {
    SignInView().environment(AppSession.mock())
}

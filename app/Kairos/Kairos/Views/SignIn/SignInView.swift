// Views/SignIn/SignInView.swift
// Kairos
//
// plex.tv PIN sign-in, then picking a server. Plain and centered, like Apple's own setup screens.

import KairosKit
import SwiftUI

struct SignInView: View {
    @Environment(AppSession.self) private var session
    @Environment(\.openURL) private var openURL

    var body: some View {
        Group {
            if case .choosingServer(let servers) = session.phase {
                ServerPickerView(servers: servers)
            } else {
                onboarding
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .safeAreaInset(edge: .top) {
            if let error = session.errorMessage {
                Banner(symbol: "exclamationmark.triangle.fill", message: error, tone: .negative, onDismiss: session.dismissError)
                    .frame(maxWidth: 480)
                    .padding(.horizontal, Theme.Spacing.lg)
            }
        }
        .animation(.snappy(duration: 0.35), value: session.phase)
    }

    private var onboarding: some View {
        VStack(spacing: 0) {
            Spacer()
            content
                .frame(maxWidth: 420)
                .padding(.horizontal, Theme.Spacing.xl)
                .transition(.opacity)
            Spacer()
            actions
                .frame(maxWidth: 420)
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.bottom, Theme.Spacing.xl)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var content: some View {
        switch session.phase {
        case .awaitingPin(let pin):
            pinEntry(pin)
        case .connecting:
            VStack(spacing: Theme.Spacing.md) {
                ProgressView().controlSize(.large)
                Text("Connecting\u{2026}").font(.body).foregroundStyle(Theme.textSecondary)
            }
        default:
            welcome
        }
    }

    @ViewBuilder
    private var actions: some View {
        switch session.phase {
        case .awaitingPin:
            VStack(spacing: Theme.Spacing.sm) {
                Button { openURL(PlexAccountService.linkURL) } label: {
                    Text("Open plex.tv/link").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                Button("Cancel", action: session.cancelSignIn)
                    .buttonStyle(.borderless)
                    .padding(.top, Theme.Spacing.xs)
            }
            .controlSize(.large)
            .buttonBorderShape(.capsule)
        case .connecting:
            EmptyView()
        default:
            Button(action: session.signIn) {
                Text("Continue with Plex").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
        }
    }

    private var welcome: some View {
        VStack(spacing: Theme.Spacing.lg) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 56, weight: .regular))
                .foregroundStyle(Theme.accent)
                .padding(.bottom, Theme.Spacing.sm)
            Text("Welcome to Kairos")
                .font(.system(.largeTitle, design: .default, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
            Text("Browse the photos on your Plex server, and back up your camera roll to it.")
                .font(.body)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
        }
    }

    private func pinEntry(_ pin: PlexPin) -> some View {
        VStack(spacing: Theme.Spacing.lg) {
            Text("Link Kairos to Plex")
                .font(.system(.title, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
            Text("Go to plex.tv/link on any device and enter this code.")
                .font(.body)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            Text(pin.code)
                .font(.system(size: 44, weight: .semibold, design: .rounded).monospaced())
                .tracking(10)
                .foregroundStyle(Theme.textPrimary)
                .textSelection(.enabled)
                .padding(.vertical, Theme.Spacing.md)
            HStack(spacing: Theme.Spacing.sm) {
                ProgressView().controlSize(.small)
                Text("Waiting for plex.tv\u{2026}").font(.footnote).foregroundStyle(Theme.textSecondary)
            }
        }
    }
}

#Preview {
    SignInView().environment(AppSession.mock())
}

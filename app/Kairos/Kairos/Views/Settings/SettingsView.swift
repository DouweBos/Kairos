// Views/Settings/SettingsView.swift
// Kairos

import SwiftUI

struct SettingsView: View {
    var body: some View {
        Form {
            SettingsSections()
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Settings")
    }
}

/// The settings themselves, shared by the macOS Settings window and the account sheet.
struct SettingsSections: View {
    @Environment(AppSession.self) private var session
    @AppStorage(KairosPreferences.Key.appearance) private var appearance = AppAppearance.system.rawValue

    var body: some View {
        Section("Appearance") {
            Picker("Appearance", selection: $appearance) {
                ForEach(AppAppearance.allCases) { Text($0.title).tag($0.rawValue) }
            }
        }
        #if os(macOS)
        UpdatesSection()
        #endif
        Section("Account") {
            Button("Sign Out", role: .destructive, action: session.signOut)
                .disabled(session.phase == .signedOut)
        }
    }
}

#Preview {
    SettingsView()
        .environment(AppSession.mock())
    #if os(macOS)
        .environment(AppUpdater())
    #endif
}

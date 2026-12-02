// Views/Settings/SettingsView.swift
// Kairos

import SwiftUI

struct SettingsView: View {
    @Environment(AppSession.self) private var session
    @AppStorage(KairosPreferences.Key.appearance) private var appearance = AppAppearance.system.rawValue

    var body: some View {
        Form {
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
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Settings")
    }
}

#Preview {
    SettingsView()
        .environment(AppSession.mock())
    #if os(macOS)
        .environment(AppUpdater())
    #endif
}

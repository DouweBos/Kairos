// Views/Account/AccountView.swift
// Kairos
//
// The Account tab: which server, how the backup is going, and settings.

import SwiftUI

struct AccountView: View {
    @Environment(AppSession.self) private var session
    @Environment(SyncViewModel.self) private var sync

    var body: some View {
        Form {
            Section {
                LabeledContent("Server", value: session.library?.serverName ?? "")
                NavigationLink {
                    SyncView()
                } label: {
                    LabeledContent {
                        Text(sync.statusLine ?? (sync.canUpload ? "" : "Off"))
                    } label: {
                        Label("Backup", systemImage: "icloud.and.arrow.up")
                    }
                }
            }
            SettingsSections()
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .photosHeader("Account", subtitle: sync.statusLine)
        .task { await sync.refresh() }
    }
}

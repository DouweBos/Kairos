// Views/Collections/AccountView.swift
// Kairos
//
// The sheet behind the account button: backup and settings, where Photos keeps iCloud and its options.

import SwiftUI

struct AccountView: View {
    @Environment(AppSession.self) private var session
    @Environment(SyncViewModel.self) private var sync

    var body: some View {
        NavigationStack {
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
            .navigationTitle("Account")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: session.hideAccount)
                }
            }
        }
    }
}

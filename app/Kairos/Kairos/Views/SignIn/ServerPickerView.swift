// Views/SignIn/ServerPickerView.swift
// Kairos
//
// The account's servers as a plain grouped list, yours first.

import KairosKit
import SwiftUI

struct ServerPickerView: View {
    let servers: [PlexServer]
    @Environment(AppSession.self) private var session

    private var owned: [PlexServer] { servers.filter(\.owned) }
    private var shared: [PlexServer] { servers.filter { !$0.owned } }

    var body: some View {
        NavigationStack {
            List {
                if servers.isEmpty {
                    Text("This account has no servers.").foregroundStyle(Theme.textSecondary)
                        .listRowBackground(Theme.surface)
                }
                section("Your Servers", owned)
                section("Shared with You", shared)
            }
            #if os(iOS)
            .listStyle(.insetGrouped)
            #else
            .listStyle(.inset)
            #endif
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Choose a Server")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Sign Out", action: session.signOut)
                }
            }
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ servers: [PlexServer]) -> some View {
        if !servers.isEmpty {
            Section(title) {
                ForEach(servers) { server in
                    Button {
                        Task { await session.choose(server) }
                    } label: {
                        Label {
                            Text(server.name).foregroundStyle(Theme.textPrimary)
                        } icon: {
                            Image(systemName: server.owned ? "house.fill" : "person.2.fill")
                                .foregroundStyle(server.owned ? Theme.accent : Theme.textSecondary)
                        }
                    }
                    .listRowBackground(Theme.surface)
                }
            }
        }
    }
}

#Preview {
    let servers = [
        PlexServer(id: "1", name: "Houwert-4", accessToken: nil, connections: [], owned: true),
        PlexServer(id: "2", name: "Spaceship Earth", accessToken: nil, connections: [], owned: false),
    ]
    ServerPickerView(servers: servers).environment(AppSession.mock())
}

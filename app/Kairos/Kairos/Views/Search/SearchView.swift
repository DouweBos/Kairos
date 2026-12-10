// Views/Search/SearchView.swift
// Kairos
//
// Search the loaded library by place, month, year or name; places to try while the field is empty.

import KairosKit
import SwiftUI

struct SearchView: View {
    @Environment(LibraryViewModel.self) private var library
    @Environment(PhotoViewerModel.self) private var viewer
    @Environment(AppSession.self) private var session

    private var query: String { session.searchQuery }

    var body: some View {
        Group {
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                suggestions
            } else if results.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                ScrollView {
                    PhotoGrid(items: results, columns: library.columnCount, thumbnailURL: { library.thumbnailURL(for: $0) },
                              open: { viewer.present($0, in: results, client: library.client) })
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .navigationTitle("Search")
    }

    private var results: [PhotoItem] {
        let terms = query.lowercased().split(separator: " ").map(String.init)
        return library.timeline.filter { item in
            let text = searchableText(for: item)
            return terms.allSatisfy { text.contains($0) }
        }
    }

    private func searchableText(for item: PhotoItem) -> String {
        var parts = [item.title, item.location?.place ?? ""]
        if let date = item.takenAt {
            parts.append(date.formatted(.dateTime.month(.wide).year()))
            parts.append(date.formatted(.dateTime.month(.abbreviated)))
        }
        return parts.joined(separator: " ").lowercased()
    }

    private var suggestions: some View {
        List {
            let places = PhotoClusters.places(library.locatedItems).prefix(12)
            if !places.isEmpty {
                Section("Places") {
                    ForEach(Array(places), id: \.name) { place in
                        Button { session.setSearchQuery(place.name) } label: {
                            Label(place.name, systemImage: "mappin.and.ellipse")
                        }
                        .foregroundStyle(Theme.textPrimary)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
    }
}

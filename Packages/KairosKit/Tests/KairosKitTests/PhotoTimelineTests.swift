// PhotoTimelineTests.swift
// KairosKitTests
//
// The timeline groups by calendar unit, oldest first like Photos, and picks a favorite as the key photo.

import Foundation
import Testing
@testable import KairosKit

struct PhotoTimelineTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func item(_ id: String, _ date: String?, favorite: Bool = false) -> PhotoItem {
        let formatter = ISO8601DateFormatter()
        return PhotoItem(id: id, kind: .photo, title: id, thumb: nil, takenAt: date.flatMap(formatter.date(from:)), isFavorite: favorite)
    }

    @Test func monthsAreOldestFirstWithUndatedFirst() {
        let items = [item("d", "2024-03-20T10:00:00Z"), item("b", nil), item("c", "2025-01-09T10:00:00Z"),
                     item("a", "2024-03-02T10:00:00Z")]
        let groups = PhotoTimeline.group(items, by: .months, calendar: calendar)
        #expect(groups.map { $0.items.map(\.id) } == [["b"], ["a", "d"], ["c"]])
    }

    @Test func keyItemPrefersAFavorite() {
        let items = [item("a", "2024-03-02T10:00:00Z"), item("b", "2024-03-03T10:00:00Z", favorite: true),
                     item("c", "2024-03-04T10:00:00Z")]
        #expect(PhotoTimeline.group(items, by: .years, calendar: calendar).first?.keyItem?.id == "b")
    }

    @Test func onThisDaySkipsThisYear() {
        let now = ISO8601DateFormatter().date(from: "2026-12-03T12:00:00Z")!
        let items = [item("old", "2023-12-03T08:00:00Z"), item("today", "2026-12-03T08:00:00Z"), item("other", "2023-12-04T08:00:00Z")]
        #expect(PhotoTimeline.onThisDay(items, now: now, calendar: calendar).map(\.id) == ["old"])
    }

    @Test func mockAlbumsHaveChildren() async throws {
        let client = MockPlexServerClient()
        let albums = try await client.albums(in: MockData.libraries[0])
        #expect(!albums.isEmpty)
        #expect(try await client.children(of: albums[1]).count == albums[1].childCount)
    }
}

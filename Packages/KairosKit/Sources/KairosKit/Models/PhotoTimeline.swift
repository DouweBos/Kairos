// Models/PhotoTimeline.swift
// KairosKit
//
// Groups a library into the years, months and days the timeline shows.

import Foundation

public struct PhotoGroup: Sendable, Hashable, Identifiable {
    public let id: Date
    public let items: [PhotoItem]

    public var start: Date { id }
    /// The photo that represents the group: a favorite when there is one, else the middle shot.
    public var keyItem: PhotoItem? {
        items.first(where: \.isFavorite) ?? (items.isEmpty ? nil : items[items.count / 2])
    }
}

public enum PhotoTimeline {
    public enum Scale: String, Sendable, CaseIterable {
        case years, months, days
    }

    /// Oldest first, as Photos reads top to bottom, and oldest first within each group. Undated items gather at the start.
    public static func group(_ items: [PhotoItem], by scale: Scale, calendar: Calendar = .current) -> [PhotoGroup] {
        let component: Calendar.Component = switch scale {
        case .years: .year
        case .months: .month
        case .days: .day
        }
        var buckets: [Date: [PhotoItem]] = [:]
        var order: [Date] = []
        for item in items {
            let key = item.takenAt.flatMap { calendar.dateInterval(of: component, for: $0)?.start } ?? .distantPast
            if buckets[key] == nil { order.append(key) }
            buckets[key, default: []].append(item)
        }
        return order.sorted().map { key in
            let items = buckets[key] ?? []
            return PhotoGroup(id: key, items: items.sorted { ($0.takenAt ?? .distantPast) < ($1.takenAt ?? .distantPast) })
        }
    }

    /// Items taken on today's month and day in earlier years, for "On This Day".
    public static func onThisDay(_ items: [PhotoItem], now: Date = .now, calendar: Calendar = .current) -> [PhotoItem] {
        let today = calendar.dateComponents([.month, .day, .year], from: now)
        return items.filter { item in
            guard let date = item.takenAt else { return false }
            let parts = calendar.dateComponents([.month, .day, .year], from: date)
            return parts.month == today.month && parts.day == today.day && parts.year != today.year
        }
    }
}

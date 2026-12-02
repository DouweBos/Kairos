// Models/PhotoClusters.swift
// KairosKit
//
// Gathers located photos into map pins; the cell size follows the map's zoom.

import Foundation

public struct PhotoCluster: Sendable, Hashable, Identifiable {
    public let id: String
    public let latitude: Double
    public let longitude: Double
    /// Newest first, so the pin shows the latest shot from there.
    public let items: [PhotoItem]

    public var place: String? { items.lazy.compactMap(\.location?.place).first }
}

public struct PhotoPlace: Sendable, Hashable, Identifiable {
    public var id: String { name }
    public let name: String
    public let latitude: Double
    public let longitude: Double
    public let items: [PhotoItem]
}

public enum PhotoClusters {
    /// Buckets photos into a grid of `cellDegrees` and pins each bucket at its photos' mean position.
    public static func cluster(_ items: [PhotoItem], cellDegrees: Double) -> [PhotoCluster] {
        let cell = max(cellDegrees, 0.000_1)
        var buckets: [String: [PhotoItem]] = [:]
        for item in items {
            guard let location = item.location else { continue }
            let key = "\(Int((location.latitude / cell).rounded(.down))):\(Int((location.longitude / cell).rounded(.down)))"
            buckets[key, default: []].append(item)
        }
        return buckets.map { key, members in
            let sorted = members.sorted { ($0.takenAt ?? .distantPast) > ($1.takenAt ?? .distantPast) }
            let latitude = members.compactMap(\.location?.latitude).reduce(0, +) / Double(members.count)
            let longitude = members.compactMap(\.location?.longitude).reduce(0, +) / Double(members.count)
            return PhotoCluster(id: key, latitude: latitude, longitude: longitude, items: sorted)
        }
        .sorted { $0.items.count > $1.items.count }
    }

    /// Named places, most photographed first.
    public static func places(_ items: [PhotoItem]) -> [PhotoPlace] {
        Dictionary(grouping: items.filter { $0.location?.place != nil }) { $0.location?.place ?? "" }
            .map { name, members in
                let latitude = members.compactMap(\.location?.latitude).reduce(0, +) / Double(members.count)
                let longitude = members.compactMap(\.location?.longitude).reduce(0, +) / Double(members.count)
                return PhotoPlace(name: name, latitude: latitude, longitude: longitude, items: members)
            }
            .sorted { $0.items.count > $1.items.count }
    }
}

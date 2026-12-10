// Views/Viewer/ViewerInfoPanel.swift
// Kairos

import KairosKit
import MapKit
import SwiftUI

/// When, what camera and where: the cards under a photo once you swipe it up, as in Photos.
struct ViewerInfoPanel: View {
    let item: PhotoItem
    let details: PhotoDetails?

    var body: some View {
        VStack(spacing: Theme.Spacing.md) {
            VStack(alignment: .leading, spacing: 0) {
                header
                if hasCamera {
                    Divider().overlay(Theme.viewerSecondary.opacity(0.4))
                    camera
                }
                if let exposure = exposureFacts, !exposure.isEmpty {
                    Divider().overlay(Theme.viewerSecondary.opacity(0.4))
                    exposureRow(exposure)
                }
            }
            .background(Theme.viewerCard, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            if let location = item.location { map(location) }
        }
        .foregroundStyle(Theme.onPhoto)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let date = item.takenAt {
                Text(Self.headline(date, hasTime: item.takenAtHasTime)).font(.system(size: 17, weight: .semibold))
            }
            Label(item.title, systemImage: "photo")
                .font(.system(size: 15))
                .foregroundStyle(Theme.viewerSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.lg)
    }

    private var hasCamera: Bool { details?.camera != nil || item.pixelSize != nil }

    private var camera: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack {
                Text(details?.camera ?? "Unknown Camera").font(.system(size: 17, weight: .medium))
                Spacer()
                if let format = details?.format {
                    Text(Self.formatName(format))
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Theme.viewerCard, in: Capsule())
                }
            }
            if let lens = details?.lens {
                Text(lens).font(.system(size: 15)).foregroundStyle(Theme.viewerSecondary)
            }
            if let summary = fileSummary {
                Text(summary).font(.system(size: 15)).foregroundStyle(Theme.viewerSecondary)
            }
        }
        .padding(Theme.Spacing.lg)
    }

    /// "12 MP • 4032 × 3024 • 2.2 MB"
    private var fileSummary: String? {
        var parts: [String] = []
        if let size = item.pixelSize {
            parts.append("\(Int((Double(size.width * size.height) / 1_000_000).rounded())) MP")
            parts.append("\(size.width) × \(size.height)")
        }
        if let duration = item.duration { parts.append(Duration.seconds(duration).formatted(.time(pattern: .minuteSecond))) }
        if let bytes = details?.fileSize { parts.append(bytes.formatted(.byteCount(style: .file))) }
        return parts.isEmpty ? nil : parts.joined(separator: " • ")
    }

    private var exposureFacts: [String]? {
        guard let details else { return nil }
        return [details.iso.map { "ISO \($0)" }, details.aperture.map { $0.replacingOccurrences(of: "f/", with: "ƒ") },
                details.exposure.map { $0.hasSuffix("s") ? $0 : "\($0) s" }].compactMap(\.self)
    }

    private func exposureRow(_ facts: [String]) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(facts.enumerated()), id: \.offset) { index, fact in
                if index > 0 { Divider().frame(height: 20).overlay(Theme.viewerSecondary.opacity(0.4)) }
                Text(fact)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.viewerSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 14)
    }

    private func map(_ location: PhotoLocation) -> some View {
        let coordinate = CLLocationCoordinate2D(latitude: location.latitude, longitude: location.longitude)
        return Map(initialPosition: .region(MKCoordinateRegion(center: coordinate, latitudinalMeters: 1_500, longitudinalMeters: 1_500)),
                   interactionModes: []) {
            Marker(location.place ?? "Photo", systemImage: "photo", coordinate: coordinate)
        }
        .frame(height: 220)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    /// "Tuesday • Dec 1, 2026 • 12:01"
    private static func headline(_ date: Date, hasTime: Bool) -> String {
        let parts = [date.formatted(.dateTime.weekday(.wide)), date.formatted(.dateTime.month(.abbreviated).day().year()),
                     hasTime ? date.formatted(date: .omitted, time: .shortened) : nil]
        return parts.compactMap(\.self).joined(separator: " • ")
    }

    private static func formatName(_ container: String) -> String {
        switch container.lowercased() {
        case "jpeg", "jpg": "JPEG"
        case "heic", "heif": "HEIF"
        default: container.uppercased()
        }
    }
}

#Preview {
    ScrollView {
        ViewerInfoPanel(item: MockData.items[1],
                        details: PhotoDetails(make: "Apple", model: "iPhone 14 Pro", aperture: "f/1.78", exposure: "1/89",
                                              iso: "250", fileSize: 2_200_000, format: "jpeg"))
            .padding()
    }
    .background(Theme.viewerBackground)
}

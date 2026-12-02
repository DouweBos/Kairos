// Views/Viewer/ViewerInfoPanel.swift
// Kairos

import KairosKit
import MapKit
import SwiftUI

/// When, where and what: the details card that slides up over a photo.
struct ViewerInfoPanel: View {
    let item: PhotoItem

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            VStack(alignment: .leading, spacing: 2) {
                if let date = item.takenAt {
                    Text(date, format: .dateTime.weekday(.wide).day().month(.wide).year())
                        .font(.system(size: 15, weight: .semibold))
                }
                Text(item.title).font(.monoCaption).foregroundStyle(Theme.textSecondary)
            }
            HStack(spacing: Theme.Spacing.lg) {
                if let size = item.pixelSize {
                    detail("aspectratio", "\(size.width) × \(size.height)")
                    detail("camera.aperture", String(format: "%.1f MP", Double(size.width * size.height) / 1_000_000))
                }
                if let duration = item.duration {
                    detail("video", Duration.seconds(duration).formatted(.time(pattern: .minuteSecond)))
                }
            }
            if let location = item.location {
                let coordinate = CLLocationCoordinate2D(latitude: location.latitude, longitude: location.longitude)
                Map(initialPosition: .region(MKCoordinateRegion(center: coordinate, latitudinalMeters: 4_000, longitudinalMeters: 4_000)),
                    interactionModes: []) {
                    Marker(location.place ?? "Photo", systemImage: "photo", coordinate: coordinate)
                }
                .frame(height: 140)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous))
                if let place = location.place {
                    Label(place, systemImage: "mappin.and.ellipse").font(.system(size: 13, weight: .medium))
                }
            }
        }
        .foregroundStyle(Theme.textPrimary)
        .padding(Theme.Spacing.lg)
        .frame(maxWidth: 420, alignment: .leading)
        .glassSurface(in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }

    private func detail(_ symbol: String, _ text: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Theme.textSecondary)
    }
}

#Preview {
    ViewerInfoPanel(item: MockData.items[1]).padding().background(Theme.viewerBackground)
}

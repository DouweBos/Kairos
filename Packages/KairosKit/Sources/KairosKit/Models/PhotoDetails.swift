// Models/PhotoDetails.swift
// KairosKit

import Foundation

/// The camera and file facts Plex reads from a photo, fetched one photo at a time for the viewer's info.
public struct PhotoDetails: Sendable, Hashable {
    public var make: String?
    public var model: String?
    public var lens: String?
    /// As Plex writes them: "f/1.8", "1/60", "250".
    public var aperture: String?
    public var exposure: String?
    public var iso: String?
    public var fileSize: Int64?
    /// The file's format, e.g. "jpeg" or "png".
    public var format: String?

    public init(make: String? = nil, model: String? = nil, lens: String? = nil, aperture: String? = nil,
                exposure: String? = nil, iso: String? = nil, fileSize: Int64? = nil, format: String? = nil) {
        self.make = make
        self.model = model
        self.lens = lens
        self.aperture = aperture
        self.exposure = exposure
        self.iso = iso
        self.fileSize = fileSize
        self.format = format
    }

    /// "Apple iPhone 14 Pro", without repeating a make the model already starts with.
    public var camera: String? {
        guard let model else { return make }
        guard let make, !model.lowercased().hasPrefix(make.lowercased()) else { return model }
        // Some makers write their name in capitals ("SAMSUNG"); Photos shows it as a word.
        return "\(make == make.uppercased() ? make.capitalized : make) \(model)"
    }
}

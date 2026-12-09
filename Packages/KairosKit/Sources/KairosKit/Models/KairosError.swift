// Models/KairosError.swift
// KairosKit

import Foundation

public enum KairosError: LocalizedError, Equatable {
    case notSignedIn
    case pinExpired
    case noReachableConnection(server: String)
    case http(status: Int)
    case invalidResponse
    case uploadFailed(filename: String)
    /// The Kairos Helper refused, with its own explanation.
    case helperRefused(message: String)

    public var errorDescription: String? {
        switch self {
        case .notSignedIn: "You're not signed in to Plex."
        case .pinExpired: "The sign-in code expired. Try again."
        case .noReachableConnection(let server): "Couldn't reach \(server)."
        case .http(let status): "The server answered with HTTP \(status)."
        case .invalidResponse: "The server sent a response Kairos couldn't read."
        case .uploadFailed(let filename): "Couldn't upload \(filename)."
        case .helperRefused(let message): message
        }
    }
}

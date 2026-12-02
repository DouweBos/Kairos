// swift-tools-version: 6.2
import PackageDescription

// Mirrors Kairos's build settings; keep in step with the root Package.swift.
let swiftSettings: [SwiftSetting] = [
  .defaultIsolation(MainActor.self),
  .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
  .enableUpcomingFeature("InferIsolatedConformances"),
  .enableUpcomingFeature("InferSendableFromCaptures"),
  .enableUpcomingFeature("GlobalActorIsolatedTypesUsability"),
  .enableUpcomingFeature("DisableOutwardActorInference"),
  .enableUpcomingFeature("MemberImportVisibility"),
]

let package = Package(
  name: "KairosKit",
  platforms: [.macOS(.v15), .iOS(.v18)],
  products: [
    .library(name: "KairosKit", targets: ["KairosKit"]),
  ],
  targets: [
    .target(name: "KairosKit", swiftSettings: swiftSettings),
    .testTarget(name: "KairosKitTests", dependencies: ["KairosKit"], swiftSettings: swiftSettings),
  ],
  swiftLanguageModes: [.v5]
)

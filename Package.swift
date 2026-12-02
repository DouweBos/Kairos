// swift-tools-version: 6.2
// Builds and tests KairosKit from the repository root. Kairos itself uses Packages/KairosKit as a local package;
// keep the targets and settings here in step with its manifest.
import PackageDescription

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
  name: "Kairos",
  platforms: [.macOS(.v15), .iOS(.v18)],
  products: [
    .library(name: "KairosKit", targets: ["KairosKit"]),
  ],
  targets: [
    .target(
      name: "KairosKit",
      path: "Packages/KairosKit/Sources/KairosKit",
      swiftSettings: swiftSettings
    ),
    .testTarget(
      name: "KairosKitTests",
      dependencies: ["KairosKit"],
      path: "Packages/KairosKit/Tests/KairosKitTests",
      swiftSettings: swiftSettings
    ),
  ],
  swiftLanguageModes: [.v5]
)

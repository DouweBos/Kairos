// swift-tools-version: 6.2
// Kairos Helper: receives camera uploads next to Plex Media Server and writes them into a photo library folder.
import PackageDescription

let package = Package(
  name: "KairosHelper",
  platforms: [.macOS(.v15)],
  products: [
    .executable(name: "kairos-helper", targets: ["KairosHelper"]),
  ],
  dependencies: [
    .package(url: "https://github.com/hummingbird-project/hummingbird.git", from: "2.5.0"),
    .package(url: "https://github.com/swift-server/async-http-client.git", from: "1.24.0"),
  ],
  targets: [
    .target(
      name: "KairosHelperCore",
      dependencies: [
        .product(name: "Hummingbird", package: "hummingbird"),
        .product(name: "AsyncHTTPClient", package: "async-http-client"),
      ]
    ),
    .executableTarget(name: "KairosHelper", dependencies: ["KairosHelperCore"]),
    .testTarget(
      name: "KairosHelperCoreTests",
      dependencies: ["KairosHelperCore", .product(name: "HummingbirdTesting", package: "hummingbird")]
    ),
  ]
)

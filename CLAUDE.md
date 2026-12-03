# Kairos

A Plex Photos client for macOS, iPhone and iPad, built with SwiftUI. It browses a server's photo libraries like Apple Photos (timeline, albums, places, a lightbox viewer) and tracks which camera-roll photos still need backing up.

## Development Guidelines

- This is not a production app. Never plan or implement data migrations — just refactor directly.
- Prefer functions on ViewModels over writing to properties directly. This makes adding analytics easier later.
- ViewModels use `@Observable` and `@MainActor`. `AppSession` owns sign-in, the chosen server and every per-server ViewModel; menus and `-KairosAction` go through `AppSession.handle(_:)`.
- Never move toolbar items out of `.toolbar {}` into the view hierarchy.
- One multiplatform target (macOS 15, iOS 18). Keep platform splits in `#if os(...)` at the smallest scope. Sparkle is macOS only.
- PMS can't receive uploads (it removed the endpoint in 1.31.2), so camera upload goes through the Kairos Helper container in `helper/` (Swift + Hummingbird; `cd helper && swift build && swift test`). See `docs/CAMERA_UPLOAD.md` before touching sync, and keep the helper's API and `KairosHelperDestination` in step.

## KairosKit

`Packages/KairosKit` is the UI-free engine: the plex.tv and server clients, the models, timeline grouping, map clustering, the sync planner and their mocks. The root `Package.swift` re-exports it.

- No SwiftUI, AppKit, UIKit or Photos in KairosKit.
- All network I/O goes through `PlexTransport`, so tests stub it.
- Keep `swift build && swift test` at the repository root green, along with the app's build and tests.
- KairosKit's `Package.swift` and the root one must keep the same targets and settings.

## Design system

1. All colors come from `Theme` (asset catalog tokens, light and dark). No `Color.red`, `Color(red:)`, hex or platform colors in views. The one exception is `GeneratedArtwork`, the stand-in photo content.
2. Content sits in cards (`.card()`, or `.panel()` for edge-to-edge lists) on `Theme.background`. Photo grids run edge to edge, the way Photos shows them.
3. Chrome that floats over photos (scale picker, month headers, viewer bars, map chips) uses `.glassSurface(in:)`: Liquid Glass on macOS/iOS 26, a material before that.
4. SF Symbols only, no emoji.
5. Reusable components live in `DesignSystem/` (tokens and primitives) or `Components/` (photo-specific), each with a `#Preview`. Check both before building a one-off.
6. Load server images through `RemoteImage` / `ImagePipeline`, never `AsyncImage`, so thumbnails are cached and downsampled.

## Build and test

```sh
swift build && swift test   # KairosKit, from the repository root
cd app/Kairos
xcodebuild -project Kairos.xcodeproj -scheme Kairos -derivedDataPath build -destination 'platform=macOS,arch=arm64' build
xcodebuild -project Kairos.xcodeproj -scheme Kairos -derivedDataPath build -destination 'platform=macOS,arch=arm64' test -only-testing:KairosTests
xcodebuild -project Kairos.xcodeproj -scheme Kairos -derivedDataPath build -destination 'generic/platform=iOS Simulator' build
```

For local builds without a paid account, append `CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=`.

Dev launch flags: `-KairosMockServer YES` runs against an in-memory server with four years of fixture photos, albums and places (no plex.tv). `-KairosSignedOut YES` starts the mock at sign-in. `-KairosTab library|albums|places|sync|settings` picks the tab. `-KairosScale years|months|all` picks the library scale. `-KairosOpenPhoto <index>` opens the viewer on that timeline photo. `-KairosAction <KairosAction rawValue>` (e.g. `syncNow`) runs once signed in. `-KairosAppearance dark|light` forces an appearance.

Never upload to, rate or delete from a real Plex server or photo library while testing. Use the mock server, and a scratch dir under `/tmp` for files.

Releases: run the Release workflow on `main` with a `beta` or `production` channel. It runs `fastlane mac release`, which takes the version from the pending changesets, signs, notarizes and appends to the Sparkle appcast served through houwert.dev/kairos/updates. Only the Mac build ships this way.

## Conventions

- Files under 500 lines, views under 300; split when approaching that.
- Commit when a thing is done. Every feature, fix or refactor gets its own commit the moment it works, with its tests and docs, so each one stands alone and is revertable. If several unrelated changes have piled up in the tree, split them by hunk rather than committing one lump.
- Commit messages: Conventional Commits, `type(scope): subject`, one short lowercase subject.
- Comments explain why, in 1–2 lines, describing the code as it stands.
- User-facing changes add a changeset: `.changeset/<name>.md` with front matter `"kairos": minor` (new features) or `"kairos": patch` (fixes), and a short note for users (a `- ` list for several). These become the release notes and set the version bump. Never write `major`: Kairos stays 0.x until 1.0 is a deliberate decision, and the release lane rejects it.
- See `docs/CONVENTIONS.md` for protocols, naming and testing.

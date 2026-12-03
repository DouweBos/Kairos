# Kairos

A Plex Photos client for Mac, iPhone and iPad, built with SwiftUI.

## Features

- Sign in with Plex (plex.tv/link) and pick any server you own or that's shared with you
- A Photos-style timeline: Years, Months (with On This Day) and All Photos, with pinch or ⌘+/⌘− to resize the grid
- A full-screen viewer: swipe between photos, pinch or double-tap to zoom, swipe down to close, a filmstrip, and an info panel with a map
- Places: a map of where your photos were taken, with photo pins that merge as you zoom out
- Albums from your Plex photo libraries
- Camera-roll backup to your Plex photo library through the [Kairos Helper](helper/README.md), a small Docker container for Unraid and other servers. Uploads resume after interruptions, and a photo from several devices is stored once.
- Liquid Glass on macOS and iOS 26, with light and dark themes

## Download

Signed, notarized Mac builds with automatic updates will be at [houwert.dev/kairos](https://houwert.dev/kairos).

## Requirements

- macOS 15+ or iOS/iPadOS 18+
- Xcode 26+ to build (Swift tools 6.2)
- A Plex Media Server with a photo library

## Building from source

```sh
git clone https://github.com/DouweBos/Kairos.git && cd Kairos
swift build && swift test   # KairosKit
cd app/Kairos
xcodebuild -project Kairos.xcodeproj -scheme Kairos -derivedDataPath build \
  -destination 'platform=macOS,arch=arm64' build CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=
open build/Build/Products/Debug/Kairos.app --args -KairosMockServer YES
```

`-KairosMockServer YES` runs without a Plex account. Or open `app/Kairos/Kairos.xcodeproj` in Xcode, pick your own team under Signing & Capabilities, and run the `Kairos` scheme on a Mac or an iOS simulator. KairosKit comes in from `Packages/KairosKit` as a local package; the only remote dependency is [Sparkle](https://github.com/sparkle-project/Sparkle), on macOS.

## Architecture

### Directory Structure

```
Packages/KairosKit/      # UI-free engine
├── Client/              # PlexTransport, PlexAccountService (plex.tv), PlexServerClient (PMS)
├── Models/              # PlexServer, PhotoItem, PhotoTimeline, PhotoClusters, KairosError
├── Sync/                # LocalAsset, UploadLedger, SyncPlanner, CameraUploadDestination
└── Mocks/               # MockData and mock clients for previews, tests and -KairosMockServer

helper/                  # Kairos Helper: the upload receiver container (Swift, Hummingbird)

app/Kairos/Kairos/
├── Commands/            # Menu commands and KairosAction
├── Components/          # Photo tiles, grids, RemoteImage, the sign-in mosaic
├── DesignSystem/        # Theme tokens, cards, glass, banners, empty states, scale picker, toast
├── Domain/              # AppSession, the PhotoKit library behind LocalPhotoLibraryProtocol
├── Models/              # App-only value types (tabs, appearance)
├── Mocks/               # MockLocalPhotoLibrary
├── Updates/             # Sparkle (macOS)
├── Utilities/           # Image pipeline, keychain, client info, launch flags
└── Views/
    ├── Library/         # Timeline: Years, Months, All Photos
    ├── Viewer/          # Lightbox, zoomable photo, filmstrip, info panel
    ├── Albums/          # Album grid and album contents
    ├── Places/          # Photo map
    ├── Sync/            # Camera upload status
    ├── SignIn/          # PIN sign-in and server picker
    ├── Settings/        # Preferences
    └── Root/            # Tabs and the viewer overlay
```

### Key Patterns

- **Protocol-driven**: Views and ViewModels depend on `PlexServerClientProtocol`, `PlexAccountServiceProtocol` and `LocalPhotoLibraryProtocol`. Previews, tests and `-KairosMockServer` swap in the mocks.
- **Observable ViewModels**: every ViewModel is a `@MainActor @Observable` class injected with `.environment()`.
- **AppSession**: one object per window that owns sign-in, the chosen server, the per-server ViewModels and the viewer, and handles every `KairosAction`.
- **Progressive timeline**: the first page of a library shows at once and the rest streams in; `PhotoTimeline` regroups into years, months and On This Day as pages arrive.
- **Cached images**: `ImagePipeline` downsamples and caches the photo transcoder's output in memory and on disk.

### Data Flow

```
plex.tv / PMS JSON  →  PlexTransport  →  PlexAccountService / PlexServerClient  →  Models  →  ViewModels  →  Views
                                                                                 (KairosKit)  (@Observable)  (SwiftUI)
```

## License

Copyright (c) 2026 Douwe Bos.

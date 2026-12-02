# Kairos — Development Conventions

The patterns, naming rules and constraints every change follows.

---

## 1. Protocol-First Development

Every feature starts with the protocol, not the concrete type.

- Views and ViewModels reference protocol types (`any PlexServerClientProtocol`,
  `any LocalPhotoLibraryProtocol`), never concrete implementations.
- Engine protocols and their implementations (`PlexAccountService`, `PlexServerClient`)
  live in `Packages/KairosKit`; app-only ones (PhotoKit) live in `Domain/`.
- Every protocol has a `Mock*` implementation for previews and tests.

```swift
// Correct — depends on protocol
final class LibraryViewModel {
    let client: any PlexServerClientProtocol
}

// Wrong — depends on concrete type
final class LibraryViewModel {
    let client: PlexServerClient
}
```

---

## 2. Observable ViewModels

All ViewModels are `@MainActor @Observable` classes. Do **not** use
`ObservableObject` / `@Published`. Inject them with `.environment()` and read
them with `@Environment(ViewModel.self)`.

Prefer functions on ViewModels over writing their properties from views
(`viewModel.select(library)`, not `viewModel.selectedLibrary = library`); state is
`private(set)`.

---

## 3. MainActor Isolation

- The app and KairosKit build with default `MainActor` isolation.
- Network and file work is `async`; never block the main thread.
- Never `DispatchQueue.main.async` — use `await MainActor.run { }` or a `@MainActor` task.

---

## 4. Async / Await Everywhere

- Use `async throws` for all I/O: plex.tv, the server, PhotoKit exports.
- Support `Task.isCancelled` in long operations (sign-in polling, uploads).

---

## 5. Value Types for Data

Models crossing protocol boundaries (`PlexServer`, `PhotoItem`, `LocalAsset`, …) are
`Sendable` structs or enums.

---

## 6. Error Handling

Domain errors are `LocalizedError` enums (`KairosError`). ViewModels catch them and
expose `errorMessage: String?`, which views show in a `Banner`.

---

## 7. SwiftUI Patterns

- Views are thin; logic lives in ViewModels.
- Previews inject mocks (`MockPlexServerClient`, `MockLocalPhotoLibrary`, `AppSession.mock()`).
- Platform differences stay behind `#if os(macOS)` / `#if os(iOS)` in the smallest scope possible.

| State type | Owned by |
|---|---|
| Transient UI state (selection, zoom) | `@State` in the view |
| Shared domain state | ViewModel (`@Observable`) |
| Session (sign-in, server, view models) | `AppSession` via `.environment` |
| Preferences | `@AppStorage` with keys from `KairosPreferences.Key` |
| Secrets (plex.tv token) | `KeychainStore` |

---

## 8. Naming Conventions

| Category | Convention | Example |
|---|---|---|
| Protocols | `*Protocol` suffix | `PlexServerClientProtocol` |
| ViewModels | `*ViewModel` suffix | `LibraryViewModel` |
| Views | Descriptive noun phrase | `PhotoViewer` |
| Mocks | `Mock*` prefix | `MockPlexServerClient` |
| Value types | Plain noun | `PhotoItem`, `LocalAsset` |
| Actions | Verb phrase cases | `KairosAction.syncNow` |
| Errors | Plain enum | `KairosError` |

File names match the primary type they declare.

---

## 9. KairosKit

`Packages/KairosKit` is the UI-free engine: the Plex clients, models, the sync planner and their mocks.
No SwiftUI, AppKit, UIKit or Photos in it. The root `Package.swift` and the package's own manifest
keep the same targets and settings. `swift build && swift test` from the repository root must stay green.

---

## 10. Xcode Project — Folder References

The Xcode project uses `PBXFileSystemSynchronizedRootGroup` (Xcode 16 folder
references). Any `.swift` file added inside `app/Kairos/Kairos/` compiles without
touching `project.pbxproj`. Never revert to explicit file references.

The app is one multiplatform target (macOS 15, iOS 18). Sparkle links on macOS only
(a `platformFilters = (macos)` build file); its code sits in `#if os(macOS)`.

---

## 11. Keyboard Shortcuts and Menu Commands

Menu commands live in `Commands/` and dispatch `KairosAction`s through
`AppSession.handle(_:)`. Toolbar items stay inside `.toolbar {}`.

---

## 12. Testing

- App tests live in `KairosTests/` (Swift Testing), KairosKit tests in `Packages/KairosKit/Tests`.
- Use mocks for all ViewModel tests; use a throwaway `UserDefaults(suiteName:)` for anything persisted.
- Never upload to or delete from a real server or photo library in tests.

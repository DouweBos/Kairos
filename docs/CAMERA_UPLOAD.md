# Camera upload

Plex Media Server can't receive uploads, so Kairos backs up through the **Kairos Helper** (`helper/`). This small container runs next to Plex, writes files into a folder of a Plex photo library, and Kairos asks Plex to scan that folder every 25 uploads and at the end of a run, so the library fills in while it backs up. `KairosHelperDestination` is the app's side of it. Photos are keyed by their iCloud cloud identifier, so the same photo from several devices is stored once. See `helper/README.md` for setup and the API.

## Why

Plex Media Server removed its upload endpoint in **1.31.2** (PMS commit `61e4b6bb`, "LRH: Removed camera upload.", February 2023). Plex for iOS and Android had already dropped the feature in May 2021. Leftovers in current PMS do nothing on their own: the `camera_upload` feature flag, `User::canCameraUpload()`, `allowCameraUpload` in `/media/providers`, and the unused `Content-Range` parsing in `HttpRequest`.

## The removed protocol

Kept here so a restored or replacement endpoint can follow it.

`POST /library/metadata` with `X-Plex-Token` and `X-Plex-Client-Identifier`, and these query parameters:

| Parameter | Meaning |
|---|---|
| `sectionID` | Target photo library |
| `locationID` | Section location (iOS used the first one) |
| `filename` | Original file name |
| `type` | `13` photo, `12` clip |
| `createdAt` | Epoch seconds (UTC) |
| `subdirectory` | Optional folder under the location |
| `organizeByDate` | Optional, files under `year/month/` |

The body is the raw file with `Content-Length`. It is not multipart. Uploads resume in three steps:

1. **Probe**: `Content-Length: 0`, `Content-Range: bytes */<size>`. The server answers `404` (new), `200` + `MediaContainer` (already there, skip), `308` with `Range: 0-N` (resume at N+1), or `409` (another upload is in progress).
2. **Upload** the full body. `200` returns the new item.
3. **Resume** with `Content-Range: bytes X-(size-1)/size`. `416` means the range didn't match.

The server spotted duplicates by matching the same `createdAt`, the original filename (case-insensitive) and the part size, then the content hash.

Client behaviour worth keeping: photos only or with videos, Wi-Fi only by default, oldest first resuming from the last uploaded asset, retrying a failed asset up to 3 times, and sending HEIC/HEIF converted to JPEG (90% quality, EXIF and GPS kept) because Plex can't read HEIC. Edited photos and videos upload in their edited form, named like the original.

## Other routes

- Restoring an ingest endpoint in PMS that follows the protocol above would remove the need for the helper. `CameraUploadDestination` maps onto it directly.

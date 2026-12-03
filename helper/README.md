# Kairos Helper

Plex Media Server can no longer accept uploads, so Kairos backs up camera rolls through this small container instead. It runs next to Plex, receives photos and videos from the Kairos app, and writes them as ordinary files into a folder of a Plex photo library. Kairos then asks Plex to scan that folder.

- **No credentials stored.** Each uploader sends their own Plex token. The helper checks it against your server and accepts it only if it can see a photo library.
- **Stored once.** The app keys each photo by its iCloud identifier, so the same photo from your iPhone and your iPad lands once.
- **Never overwrites.** A name clash becomes `IMG_1234 (2).HEIC`, and files keep their original name, format (HEIC stays HEIC) and date.
- **Resumable.** Uploads arrive in chunks, and an interrupted one picks up where it stopped.

## Unraid

1. Create the folder the uploads should go to, inside a share your Plex photo library already includes, e.g. `/mnt/user/photos/Kairos`.
2. In **Docker → Add Container**, paste `https://raw.githubusercontent.com/DouweBos/Kairos/main/helper/unraid/kairos-helper.xml` as the template URL, or add the `ghcr.io/douwebos/kairos-helper` image by hand with the settings below.
3. Set **Upload folder** to that folder and **PLEX_URL** to your server (e.g. `http://192.168.1.10:32400`).
4. Set **PLEX_PATH** to the same folder as your Plex container sees it, e.g. `/data/photos/Kairos` if Plex mounts `/mnt/user/photos` at `/data/photos`. Kairos uses it to scan just the new photos. Without it, turn on *Scan my library automatically* in Plex.
5. In Kairos, open **Uploads** and enter `http://<unraid-ip>:7459`.

The container runs as `99:100` (nobody:users), so Plex and your SMB shares can read what it writes.

## Settings

| Variable | Default | |
|---|---|---|
| `PLEX_URL` | (required) | Plex as the container reaches it |
| `PLEX_PATH` | | The upload folder as Plex sees it |
| `PATH_TEMPLATE` | `{device}/{year}/{year}-{month}` | Tokens: `{device}` `{year}` `{month}` `{day}` |
| `MAX_UPLOAD_GB` | `50` | Largest single file |
| `MIN_FREE_GB` | `2` | Free space to keep on the share |
| `PORT` | `7459` | |

State lives in `.kairos/` inside the upload folder: partial uploads, and an index of which photos are already stored. Deleting a photo from the folder doesn't make Kairos upload it again. Delete its entry in `.kairos/index` too if you want it back.

## API (v1)

All `/v1` calls need `X-Plex-Token`.

- `GET /health`: `ok`, no token needed.
- `GET /v1/info`: `{version, plexPath, pathTemplate}`.
- `GET /v1/assets/{key}`: `{state: missing|partial|complete, offset, path}`.
- `PUT /v1/assets/{key}?filename=&createdAt=&device=`: send the chunk as the body, with the `Upload-Offset` and `Upload-Length` headers. The response is `202` (partial, with the new offset), `200` (complete, with the path), `409` (resume from the returned offset), `413` (too large) or `507` (the share is too full).

## Development

```sh
cd helper
swift build && swift test
PLEX_URL=http://127.0.0.1:32400 UPLOAD_ROOT=/tmp/kairos-uploads swift run kairos-helper
```

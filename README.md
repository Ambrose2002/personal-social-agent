# Stillroom

A quiet, native macOS studio for choosing what to share. SwiftUI interface, Apple Photos album access, local content planning, and a human approval gate. No paid API, subscription, analytics, or AI account is needed.

**Current release: 0.1 — functional first version for still photos.** Google Drive for desktop handles cloud upload. Publication is manual. Live Photos become still JPEGs; video and automated social publishing are not implemented.

## Try it

Requirements: macOS 14 or later, Xcode with Swift 6 or later. The build uses only Apple frameworks and the Swift standard library; there are no package downloads.

```sh
./scripts/build-app.sh
open build/Stillroom.app --args --demo
```

The demo uses illustrations drawn in SwiftUI. It does not request Photos permission, sync files, or save demo drafts. Choose **Use my photos** to leave the demo. Always launch the `.app` bundle for Photos access: it contains the required permission description. `swift run` is useful for development but is not the supported way to connect Photos.

The build script creates a locally signed app without a paid Apple Developer membership. It is not notarized for distribution. Build from source on each Mac if downloading an app is blocked by macOS. Intel Macs can build natively; the included local binary, when supplied separately, is Apple silicon only.

## Your first real plan

1. In Apple Photos, create a normal album, such as **Approved for sharing**. Add only images you are comfortable uploading to Google Drive. Adding an image to this album is your cloud-upload consent; it is separate from post approval.
2. Open **Connections → Connect Apple Photos**, grant permission yourself, and select that exact album. Stillroom lists album names and reads image content only from the selected album. Hidden assets are excluded.
3. Install [Google Drive for desktop](https://support.google.com/drive/answer/10838124), sign in there, and select a dedicated folder inside **My Drive** in Stillroom. The app stores a folder bookmark, never Google credentials. Choosing an ordinary local folder also works, but does not make it a cloud folder.
4. In **Approved album**, choose **Prepare for Drive** and confirm. Stillroom makes metadata-stripped JPEG copies, at most 4096 pixels on the longest edge. Check Google's own sync status to confirm they reached the cloud. Stillroom reports local preparation only.
5. In **Your voice**, choose three or four posts per plan, a caption starting point, and personal privacy reminders. These reminders are for human review, not an automated privacy detector.
6. Choose **Create drafts**. The local planner selects not-yet-planned images in album date order and spaces their suggested dates. Further plans continue after the existing plan. No photo is sent to a model, and captions make no invented claims about its contents.
7. Open a draft, inspect the entire image, edit the caption/date, and tick both review checks. Choose **Approve this version**. Changes to the caption or date invalidate approval. A changed or removed album image requires a fresh draft.
8. Choose **Export approved post** to create a folder with `photo.jpg`, `caption.txt`, and a short publishing note in your Drive destination. Upload that image and caption manually in the social platform of your choice. Nothing is automatically published or scheduled.

## What is free

- All planning and image processing run on your Mac using Apple frameworks.
- No model provider, social API, hosted backend, OAuth project, or paid scheduler is used.
- A personal Google account includes **up to 15 GB shared across Drive, Gmail, and Photos**. Stillroom never upgrades an account or purchases storage. Uploads can stop when existing free storage is full. See [Google's storage explanation](https://support.google.com/drive/answer/6374270).
- Google Drive is an optional, separately installed transport. You can use a normal local destination entirely offline, with originals already downloaded in Photos.

## Privacy and boundaries

- No personal media, Google/Instagram credentials, Photos identifiers, or real profile data belong in Git. Generated files, images, videos, keys, and local state are excluded. The repository check adds a second layer; it is not a comprehensive secret scanner.
- Real state lives at `~/Library/Application Support/Stillroom/state.json`, outside this repository. It includes album identifiers, drafts, approvals, your profile, and the destination bookmark. This local file is **not encrypted by the app**; protect your Mac/account and backups accordingly.
- Export JPEGs are rendered anew rather than copying source metadata. GPS, EXIF capture dates, IPTC metadata, and original filenames are not carried over. Private details visible in pixels, including faces and text, remain visible.
- Source Photos assets are never edited or deleted. Sync is incremental and additive: a new source revision gets a new opaque filename. Removing an image from the album stops future exports but **does not erase old local/cloud copies**. Delete unwanted copies yourself in Drive and account for Drive's Trash/retention behavior.
- Thumbnails remain in memory. Original downloads from iCloud are off by default; opt in only in Connections. Preview requests always keep network access off.
- The approval digest detects ordinary stale changes, not malicious edits by someone with access to your local account. Output path checks reject code repositories and symlink destinations; do not use an output directory controlled by untrusted local software.
- Cloud uploads can start as soon as files reach the destination folder. Approving a post is a second gate for publishing exports, not the gate for album sync.

## Development and verification

```sh
swift test
./scripts/build-app.sh
python3 scripts/check-repository.py
```

Tests cover approval revocation, changed/removed assets, deduplication, planning rhythm, safe output paths, metadata stripping, invalid images, export file contents, and persistence. The GitHub workflow repeats the tests and build on a macOS runner.

Read [architecture](docs/ARCHITECTURE.md), [manual acceptance checks](docs/ACCEPTANCE.md), and [source references](docs/REFERENCES.md). The real Photos permission flow and Google cloud round trip require your own account and designated album; they are not implied by a passing unit test or demo.

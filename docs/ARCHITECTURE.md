# Architecture

Stillroom is a Swift 6 package with a native SwiftUI executable and a separate testable core. Minimum deployment target: macOS 14.

| Component | Responsibility |
|---|---|
| `StillroomCore/Models.swift` | Local profile, media revisions, draft/approval states, deterministic planner |
| `StillroomCore/PrivateJPEG.swift` | ImageIO pixel rendering and new JPEG encoding without source metadata |
| `StillroomCore/SafeFiles.swift` | Repository/path checks, atomic writes, approved export bundles |
| `Stillroom/PhotosService.swift` | On-demand authorization, exact album lookup, image-only fetches, revision checks |
| `Stillroom/AppModel.swift` | Main-actor observable UI state, sync orchestration, persistence, isolated demo |
| `Stillroom/*View.swift`, `PostEditor.swift` | Sidebar, studio, library, planning cards, settings, review sheet |

## Data flow

`Photos approved album → current image pixels → metadata-stripped JPEG → user-selected Drive folder → Drive for desktop`

`Local template + selected photo reference → draft → human review → approval tied to content/date/revision → fresh album validation → manual-publishing bundle`

Stillroom does not contain a network client, cloud API tokens, social credentials, telemetry, language-model integration, or a background service. PhotoKit can download originals via the user's existing iCloud account only when explicitly enabled. The separate Drive app handles network authentication and transfer.

## Approval state

A new post starts in `draft`. Approval stores a digest of the asset identifier, asset revision, caption, and suggested date. Caption/date edits revoke approval. The digest also catches direct mutation of an asset revision. Export requires a matching current album member and a valid approval, re-fetches the image, and rechecks membership/revision before writing. Successful export records `exported`; this means a file bundle was produced, not that a social post went live. Repeated export is allowed and produces a fresh folder.

The sheet disables approval until both human checkboxes are checked and an image preview exists. The core independently enforces nonempty captions, approval validity, and current membership. Checkboxes express a human decision; they are not an automatic classifier.

## Storage

The only persistent app data is a local JSON file in Application Support. It is atomically replaced; a corrupt file is preserved and saving is disabled for that session rather than silently overwriting it. The user can restore their own backup after quitting. There is currently no in-app migration/recovery UI.

Output goes beneath `Stillroom-<random workspace ID>/Album` and `Stillroom-<random workspace ID>/Ready to publish` within the selected folder. Album image names are SHA-256 digests of identifier and revision, not source filenames. Caption bundles do not contain Photos identifiers or the user's profile. The random workspace directory prevents collisions between installations; it is not encryption.

Album sync skips already present revision filenames, retries failed items on the next run, and leaves existing exports alone. It does not verify cloud completion or reconcile remote edits. Image metadata removal runs off the main actor; UI state updates occur on the main actor. Visible card previews are downsampled and held in a bounded in-memory cache.

## Deliberate limits

- Still photos only; Live Photo motion, video, audio, RAW fidelity, and original-resolution archives are outside this release.
- No image understanding or generative model. Templates are transparent and editable; people review the actual content.
- No automatic public posting or scheduler. Dates guide manual publishing.
- No background album watcher; sync occurs only when requested while the app is open.
- No remote quota or transfer API: Drive's own interface is the authority for connection state and completed uploads.
- Ad-hoc local signing, not App Store distribution or notarization.
- The app is not sandboxed. It relies on macOS Photos consent, the selected folder, and code-level scope checks; do not interpret it as a security boundary against another process running as the same user.

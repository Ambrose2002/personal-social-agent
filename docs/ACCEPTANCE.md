# Acceptance checks

## Verified during initial development

- Swift 6 debug build on Apple silicon.
- 18 automated tests, including a synthetic GPS/EXIF-bearing image rendered into a clean JPEG.
- Release `.app` build with the Photos purpose string and local code signature.
- Native demo window inspected visually in dark appearance.
- Opened a planning card: approval was disabled before both checkboxes were checked.
- Checked both boxes and approved: export remained disabled in demo mode.
- Edited the approved caption: both checkboxes reset, approval became unavailable, and saving returned the post to draft.
- Weekly plan cards displayed updated captions and draft status.

## Run with your own test album before real use

Use a small album of non-sensitive test pictures and a dedicated Drive folder. These checks require macOS permission and a signed-in Drive account and have not been completed by the automated test suite.

1. Launch the built app without `--demo`. Verify it requests no Photos permission at startup.
2. Deny Photos access when you choose Connect. Verify an actionable error. Grant access in System Settings and reconnect.
3. Select one album. Verify images in other albums are absent; hidden items are absent. Check duplicate album names are disambiguated by selection and content, not by name matching in code.
4. Select a dedicated My Drive folder, prepare the album, and confirm files appear in Drive's web interface after Drive reports completion. Check account quota and a paused/offline Drive client: Stillroom must only claim local preparation.
5. Repeat sync. Existing revision files should be skipped. Edit one source image; refresh and sync again. A new revision file should appear, with the previous copy retained.
6. Remove a drafted image from the approved album, then try to approve/export. Verify rejection. Re-add it if desired and create a fresh draft.
7. Revoke Photos permission after drafting and try to export. Verify rejection.
8. Inspect an exported JPEG using a metadata viewer. GPS and original EXIF dates should be absent; image orientation should be correct. Confirm that visible addresses/text/faces still require human review.
9. Use an iCloud-only image: default sync should fail helpfully without downloading; after opting into downloads, retry. Preview may require downloading the original in Apple Photos and refreshing the view.
10. Approve a post and export. Check the JPEG and exact caption; verify no social platform was contacted. Change its caption/date, save, and confirm approval is revoked.
11. Quit/reopen. Real drafts and folder selection should persist; demo edits should not persist. Change/remove the destination folder and confirm a safe error or folder reselection.
12. Check the minimum supported macOS version, light appearance, keyboard navigation, VoiceOver, and long captions/album names. Intel builds should be verified on an Intel Mac.

## Before every push

Stage only reviewed source/docs, run `swift test`, `./scripts/build-app.sh`, `python3 scripts/check-repository.py`, and `git diff --cached --check`. Do not stage build products, screenshots, user profiles, private media, or credentials. No test requires real personal media.

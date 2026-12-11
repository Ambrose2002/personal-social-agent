# Working on Stillroom

Keep the app free of paid APIs, analytics, real media, account credentials, and personal profile data. Use only the explicitly selected Photos album. Never weaken the per-version human approval requirement. Do not automatically publish or delete cloud files.

Use SwiftUI and Apple frameworks. Keep privacy/approval behavior in the core and test it with synthetic data. Verify `swift test`, the release app build, repository hygiene, and staged diff before pushing. Document limits honestly: local preparation is not proof of cloud upload, and suggested dates are not automatic publishing.

Do not access a developer's real Photos library for tests. Use demo mode or synthetic images. Account sign-in and initial album/folder selection belong to the user. Preserve existing local state and never put it in this repository.

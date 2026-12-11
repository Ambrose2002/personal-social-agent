# References and implementation guidance

- [Apple PhotoKit asset collections](https://developer.apple.com/documentation/photos/phassetcollection): selecting an album by its local identifier and fetching its members.
- [Apple PHImageManager](https://developer.apple.com/documentation/photos/phimagemanager): requesting the current image representation.
- [Google Drive for desktop](https://support.google.com/drive/answer/10838124): files in the Drive folder are transported by Google's desktop client, which exposes actual sync status.
- [Google personal storage limits](https://support.google.com/drive/answer/6374270): shared free account quota; no assumption of unlimited cloud storage.
- [SwiftUI Agent Skill by Antoine van der Lee](https://github.com/AvdLee/SwiftUI-Agent-Skill): reviewed public authoring guidance for native SwiftUI state ownership, view composition, navigation, accessibility, and current API use. Reviewed checkout: `62bd760f005093d1e2e4de5db156e456a5f96400`. Guidance was read; no third-party scripts were executed and no package dependency was added. The app uses its own implementation and Apple's frameworks.

References were consulted during implementation on December 11, 2026. External service behavior and quotas can change; the app makes no paid-service commitments.

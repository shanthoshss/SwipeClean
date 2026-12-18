# SwipeClean

A SwipeWipe-style photo cleaner for iPhone. Swipe left to mark a photo for deletion, right to keep it. Nothing is deleted until you review and confirm, and iOS keeps deleted items in Recently Deleted for 30 days.

- Sources: All Photos, Screenshots, Last 30 Days, Videos
- Undo, review grid (tap to keep instead), estimated space freed, lifetime stats
- SwiftUI, iOS 16+, no third-party dependencies

## Get the .ipa

The project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen) and built by GitHub Actions on a macOS runner, so you don't need a Mac.

1. Push to `main`, or open the **Actions** tab and run **Build IPA** manually.
2. When it finishes, download `SwipeClean-ipa` from the run's **Artifacts** (unzip to get `SwipeClean-unsigned.ipa`).
3. Or push a tag like `v1.0` and the .ipa is attached to a GitHub Release.

## Install on your iPhone

The .ipa is **unsigned**, so iOS won't open it directly. Sign and install it with one of:

- [Sideloadly](https://sideloadly.io) (Windows/macOS) using your free Apple ID (apps expire after 7 days)
- [AltStore](https://altstore.io)
- Your own signing certificate, if you have a paid Apple Developer account

## Build locally (Mac)

```sh
brew install xcodegen
xcodegen generate
open SwipeClean.xcodeproj
```

Change `bundleIdPrefix` / `PRODUCT_BUNDLE_IDENTIFIER` in `project.yml` if you want your own bundle ID.

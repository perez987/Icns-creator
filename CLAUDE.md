# CLAUDE.md

Guidance for AI agents working in this repository.

## Project

Icns Creator is a native macOS SwiftUI app that converts PNG/JPG/HEIC/TIFF/PSD images into `.iconset` folders or `.icns` files. It is a fork of [alptugan/icns-creator](https://github.com/alptugan/icns-creator), maintained by perez987.

- Language: Swift 5, SwiftUI + AppKit
- Deployment target: macOS 13.5
- Bundle ID: `com.alptugan.icns-creator`
- The app is **sandboxed**, uses the hardened runtime, and is notarized for distribution
- Dependency: [Sparkle](https://github.com/sparkle-project/Sparkle) 2.x via Swift Package Manager (the only external dependency)

## Layout

```
appcast.xml                        Sparkle update feed (served from raw.githubusercontent.com, main branch)
Scripts/
  release.sh                       Archive, Developer ID sign, notarize, build and notarize the DMG
  publish.sh                       Sparkle-sign the DMG, create the GitHub Release, update appcast.xml and push
  dmg-arrow.swift                  Draws the DMG window arrow (transparent PNG) into Xcode-project/Backgrounds/
Distribute/                        DMGs built by release.sh (git-ignored)
Images/                            README screenshots and source artwork
Xcode-project/Backgrounds/         DMG window backgrounds (background.png, @2x) used by release.sh
Xcode-project/
  Icns creator.xcodeproj           Xcode project (scheme: "icns creator")
  Icns-creator-Info.plist          Extra Info.plist keys (merged with GENERATE_INFOPLIST_FILE), Sparkle keys
  Icns creator/
    Icns_creatorApp.swift          @main App, AppDelegate, GlobalVariables, window config, menu commands
    Icns_creator.entitlements      Sandbox + Sparkle entitlements
    Model/
      IconGenerationService.swift  Shell commands (sips, iconutil), icon generation
      ImageProcessing.swift        Rounded corners, shadow, padding, format conversion
      FileSystemHelpers.swift      NSOpenPanel/NSSavePanel helpers, paths
      WindowHelpers.swift          Window resizing
      UpdaterController.swift      Sparkle SPUStandardUpdaterController wrapper
    Views/
      ContentView.swift            Main UI (.iconset and .icns tabs)
      LanguageSelectorView.swift   Language picker sheet (Cmd+L)
    {en,es,de,fr,it}.lproj/Localizable.strings
```

## Build

There is no `Package.swift`, so `swift build` doesn't work. Build with Xcode or `xcodebuild`:

```bash
cd Xcode-project
xcodebuild -project "Icns creator.xcodeproj" -scheme "icns creator" -configuration Release -derivedDataPath build build
open "build/Build/Products/Release/Icns creator.app"
```

- `Xcode-project/build/` is git-ignored. As an agent, prefer a `-derivedDataPath` in a temp/scratch folder so you don't leave build output in the repo
- Use `-configuration Debug` for quick compile checks
- Signing uses `Apple Development` with team `ER43ZD2S4U`. Outside the maintainer's machine, pass `DEVELOPMENT_TEAM=<team>` or `CODE_SIGNING_ALLOWED=NO`. An unsigned build loses the sandbox entitlements, so it can't be used to test Sparkle
- These build instructions are also in README.md ("Building from Command Line"). Keep both in sync
- There are no unit tests

## Conventions

- **Localization is mandatory.** Every user-facing string uses `NSLocalizedString("snake_case_key", comment: ...)` and must be added to **all five** `Localizable.strings` files (en, es, de, fr, it). English is the development region. Run `plutil -lint` on each file after editing.
- Menu items that open something end with `...` (three dots), as in `"Select Language..."` and `"Check for Updates..."`.
- Each window has its own `GlobalVariables` instance (created in `RootView`), so Cmd+N opens a window with fresh state. Don't move state to app level.
- Window size is fixed (626 × 626), tabbing and full screen are disabled; see `FixedWindowConfigurator`.
- Keyboard shortcuts in use: `Cmd+U` (Check for Updates), `Cmd+L` (Select Language), `Cmd+N` (New Window).
- **Don't delete commented-out code**; the maintainer asks for it to be kept.
- Add a line to the header comment of `Icns_creatorApp.swift` and to the README changelog for notable changes.
- `project.pbxproj` was edited by hand before; if you edit it by hand, keep IDs unique and check it with `plutil -lint`.

## Sparkle and the sandbox

Sparkle needs all of these to work in the sandboxed app. Don't remove them:

- `Icns_creator.entitlements`: `com.apple.security.network.client`, and the mach-lookup exceptions `$(PRODUCT_BUNDLE_IDENTIFIER)-spks` / `-spki`
- Build setting `ENABLE_OUTGOING_NETWORK_CONNECTIONS = YES`
- `Icns-creator-Info.plist`: `SUFeedURL`, `SUPublicEDKey` (`ZlKWZcBX5/V65EwhgJe0G+veSzYUiYrpJZL9dLE8vjw=`, shared across the maintainer's projects), `SUEnableInstallerLauncherService = true`, `SUScheduledCheckInterval = 604800`, `SUEnableSystemProfiling = false`

## Releasing

Releases are made with the two scripts in `Scripts/` (zsh; adapted from the maintainer's About-This-Hack project):

1. Bump `MARKETING_VERSION` (e.g. `4.1.0`) and `CURRENT_PROJECT_VERSION` (e.g. `0410`) in both the Debug and Release target configurations
2. `./Scripts/release.sh` builds `Distribute/Icns.creator-<version>.dmg`, signed with Developer ID (team `ER43ZD2S4U`), with the app and the DMG notarized and stapled. It works in `~/Library/Caches/IcnsCreatorRelease`. Options: `DMG_ONLY=1`, `DMG_TOOL=appdmg|node`
3. `RELEASE_NOTES=$'Change 1\nChange 2' ./Scripts/publish.sh` signs the DMG with Sparkle's `sign_update` (taken from the release DerivedData), creates the GitHub Release `<version>` (no "v"), rewrites the single `<item>` in `appcast.xml`, then commits and pushes it to `main`

Notes for agents:

- DMG window design: the background is transparent except for the arrow, so it follows Light/Dark mode. The arrow (curved, tapered, grey gradient, like the About This Hack DMG) is drawn by `Scripts/dmg-arrow.swift` into `Xcode-project/Backgrounds/background.png` and `background@2x.png`, which are committed; `release.sh` checks their size against the layout. After changing the layout, run `./Scripts/release.sh backgrounds` (only redraws them, builds nothing). The layout (window size, icon size and positions) is set by `WIN_W`, `WIN_H`, `ICON_SIZE`, `ICON_Y`, `APP_X`, `LINK_X` in `release.sh`
- Names the scripts depend on: scheme `icns creator` (lowercase), target and product `Icns creator`, project `Xcode-project/Icns creator.xcodeproj`, DMG `Icns.creator-<version>.dmg`. If any of these change, update both scripts
- `publish.sh` needs `appcast.xml` to keep one `<item>` with `<title>`, `<pubDate>`, `sparkle:version`, `shortVersionString`, `minimumSystemVersion`, an `<enclosure .../>` and a `<description>`
- Never run `release.sh` or `publish.sh` yourself without the user's explicit OK: they submit to Apple's notary service, create a public GitHub Release and push to `main`
- Never put a fake signature in an appcast entry for a version that has been published: Sparkle clients will fail to install it

The private EdDSA key lives in the maintainer's Keychain. Never generate a new key pair or change `SUPublicEDKey`.

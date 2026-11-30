<h1 align="center">Icns Creator</h1>

![Xcode](https://img.shields.io/badge/Xcode-15+-blue.svg)
![Swift](https://img.shields.io/badge/Swift-5+-lavender.svg)
![Platform](https://img.shields.io/badge/macOS-13+-orange.svg)

<p align="center">A native macOS app that converts images to `.iconset` or `.icns` icon files.</p>

<p align="center">
Download the app from <a href="https://github.com/perez987/Icns-creator/releases/latest">Releases</a><br>
(Supports macOS 13 up to macOS 27).<br>
</p>

|  | 
|:----|
| ![Window](Images/Screenshots/Export-iconset.png) |
| ![Window](Images/Screenshots/Export-icns.png) |

Icns Creator is a macOS application that allows you to easily create `icns` or `iconset` files from any PNG or JPG image file. With this tool, you can quickly generate high-quality icns files to use as icons for your macOS applications or generate a single appropriate .iconset file to be easily included in Xcode projects.

## Credits

 *Alp Tuğan* is the creator of the source repository [icns-creator](https://github.com/alptugan/icns-creator). The main code comes from there. I was looking for a GUI app doing this task on macOS, preferably in SwiftUI, and I came across this excellent project that met my requirements.

Some aspects of the project were not entirely to my liking, e.g. the README file, the ContentView.swift file, which was excessively long and contained functions and methods that would be better in separate classes, or the Gatekeeper recomendation as a way to bypass macOS warning in files downloaded from Internet. For this reason I made changes to README, code and structure of the Xcode project.
 
## Changelog

These are the changes I've made in this fork:

- App notarized by Apple
- Modified README.md and added README-ES.md
- Add `AppDelegate` to quit the app when the window closes
- Add localization System: English (default), German, French, Italian and Spanish with language selector
- Successfully checked from macOS Ventura up to Golden Gate
- Refactor `ContentView.swift` into domain modules: reduced `ContentView.swift` from 889→468 lines by extracting:
  - `IconGenerationService.swift`: `runShellCommand`, `processImage`, `runSipsCommand`, `generateCombinedIcns`
  - `ImageProcessing.swift`: `createRoundedImage`, image manipulation, format conversion
  - `FileSystemHelpers.swift`: `NSOpenPanel` extension, file dialogs, path operations
  - `WindowHelpers.swift`: `resizeWindow` utility
- Fix window sizing for new windows opened via Cmd+N
- Fix overlapping UI elements and adjusting spacing (the generate buttons and icon size checkboxes were overlapping with the Options group)
- Fix duplicated size in .icns names
- Updated the app to ensure Cmd+N opens new windows with independent state, preventing state inheritance between windows
- Disabled automatic window tabbing so new windows open separately instead of as tabs
- Use dropped image directory as default save location. Dialog still allows navigation to any destination; this only sets the initial location
- The UI design has been updated to make it more modern and user-friendly
- Preserve PNG alpha in `.icns` and `.iconset` export
- Add Sparkle updater system (v4.1.0): `Check for Updates...` menu item in the app menu with `Cmd+U` shortcut, localized into the 5 app languages, and `appcast.xml` feed in the repository root
- Add `release.sh` and `publish.sh` scripts to build, notarize and publish a release and update `appcast.xml`.
- DMG window without a background picture (v4.1.1): it follows Light and Dark mode and only shows the app and Applications icons with an arrow drawn by `Scripts/dmg-arrow.swift` at build time
- New curved DMG arrow with a grey gradient, like the About This Hack DMG, saved in `Xcode-project/Backgrounds/` (`./Scripts/release.sh backgrounds` redraws it)

## Features

- Simple and intuitive user interface
- Support for PNG, JPG, JPEG, TIFF, HEIC and even PSD image file formats
- Automatic generation of icns files in variable sizes
- iconset folder and individual .icns file generation
- `.iconset` exports automatically apply Apple-style rounded corners, subtle shadow, and padding to every generated PNG
- `.icns` styling options for Apple design standards (subtle shadow, corner radius, icon margin area)
- Localization system with language selector
- Automatic and manual updates with Sparkle (`Icns creator` > `Check for Updates...` or `Cmd+U`).

## Updates

Starting with version 4.1.0, Icns Creator includes the [Sparkle](https://sparkle-project.org) update framework (v2.x, added via Swift Package Manager).

- The app checks for updates automatically once a week (`SUScheduledCheckInterval` = 604800 seconds)
- You can check manually from the app menu: `Check for Updates...` (`Cmd+U`)
- The update feed is [`appcast.xml`](appcast.xml) in the root of this repository, read from `https://raw.githubusercontent.com/perez987/Icns-creator/main/appcast.xml`
- Updates are verified with an EdDSA signature (`SUPublicEDKey` in `Icns-creator-Info.plist`)
- The app is sandboxed; Sparkle works thanks to the outgoing network entitlement and the `-spks` / `-spki` mach-lookup exceptions in `Icns_creator.entitlements`, plus `SUEnableInstallerLauncherService` in `Info.plist`.

#### Publishing a new version

Two scripts in `Scripts/` automate a release (macOS only; run them from Terminal as `./Scripts/release.sh` or `sh Scripts/release.sh`):

- **`release.sh`** archives a Release build, signs it with Developer ID, notarizes and staples the app, then builds `Distribute/Icns.creator-<version>.dmg` and signs, notarizes and staples the DMG too.
- **`publish.sh`** signs that DMG for Sparkle, uploads it to a GitHub Release (tag and title `<version>`, as in earlier releases), and updates `appcast.xml` (the feed in `SUFeedURL`) on `main` with the new version, signature and release notes.

What they need, all kept out of the repository:

- A *Developer ID Application* certificate in the login keychain.
- Notarization credentials saved once with `xcrun notarytool store-credentials "notary-profile" --apple-id <Apple ID> --team-id <team>` (the app-specific password is typed at the prompt, never stored in a file).
- `appdmg` or `create-dmg` from npm (`npm install -g create-dmg` brings both).
- The Sparkle EdDSA private key in the keychain, and `gh` signed in (`gh auth login`).

Steps:

1. Raise `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in the project (Sparkle compares the build number, e.g. `4.1.0` → `0410`).
2. Build the DMG:

   ```bash
   ./Scripts/release.sh
   ```
3. Publish it, one change per line:

   ```bash
   RELEASE_NOTES=$'First line of change\nSecond line of changes' ./Scripts/publish.sh
   ```

Options for `release.sh`:

- `DMG_TOOL=appdmg release.sh` → (default, it is not necessary to use it explicitly) uses a window without a background picture (it follows Light and Dark mode) and the arrow in `Xcode-project/Backgrounds/` drawn by `Scripts/dmg-arrow.swift` (`./Scripts/release.sh backgrounds` redraws it)
- `DMG_TOOL=node release.sh` → uses the standard design of the Node tool `create-dmg`, if it is installed
- `DMG_ONLY=1 release.sh` → reuses the app notarized in the last full run and only rebuilds the DMG, which is handy for trying DMG layouts
- `ALLOW_DIRTY=1 ./release.sh` → build even with uncommitted changes (test DMG only: `publish.sh` refuses to publish it).

#### Get the Code

Clone the repository:

```bash
git clone https://github.com/perez987/Icns-creator.git
cd Icns-creator
```

#### Using Xcode

1. Open the project with Xcode
2. Select your Mac as the run destination
3. Press `Cmd+R` to build and run the app

#### Building from Command Line

The project has no `Package.swift`, so it is built with `xcodebuild` (included with Xcode). Sparkle is downloaded automatically by Swift Package Manager on the first build.

1. Open Terminal
2. Navigate to the Xcode project directory:

   ```bash
   cd Icns-creator/Xcode-project
   ```
3. Build the project:

   ```bash
   xcodebuild -project "Icns creator.xcodeproj" -scheme "icns creator" -configuration Release -derivedDataPath build build
   ```
4. Run the application:

   ```bash
   open "build/Build/Products/Release/Icns creator.app"
   ```

The project is signed with the `Apple Development` identity and the maintainer's team. If you build with your own Apple ID, add `DEVELOPMENT_TEAM=<your team ID>` to the `xcodebuild` command, or `CODE_SIGNING_ALLOWED=NO` for an unsigned local build. A build without signing doesn't keep the sandbox entitlements, so don't use it to test Sparkle updates.

## Usage for Designers & Developers

1. Prepare your image file in your preferred image editor, ensuring it has a minimum size of 1024x1024 pixels
2. Save the image file as a PNG or JPG file in a 1:1 aspect ratio for the best results
3. Open the Icns Creator application
4. Click the `Browse` button or drag & drop the image
5. The `.iconset` tab creates a single icon file (1024x1024) and a folder containing PNG files required by Xcode (`Assets.xcassets/AppIcon.appiconset` folder). These PNGs automatically receive the same rounded corners, subtle shadow and padding used for Apple-style app icons
6. The `.icns` tab creates individual .icns files in the previously selected sizes
7. Rounded corners, shadow and padding are available on the `.icns` tab. For recent macOS design standards, you should enable the options you want to apply to the generated `.icns` variants
8. The files will be created in the same directory as the original image file.

## Contribution

Contributions to Icns Creator are welcome! If you would like to contribute to the project, please follow these steps:

1. Fork the repository
2. Create a new branch for your feature or bug fix (optional)
3. Make your changes and commit them with descriptive commit messages
4. Do not delete commented codes please 😉
4. Push your changes to your forked repository
5. Open a pull request in the main repository, explaining your changes and their benefits.

## License

Icns Creator is released under the MIT License. See the [LICENSE](https://github.com/perez987/icns-creator/blob/main/LICENSE.md) file for more information.

## Acknowledgements

- The Icns Creator app was inspired by the need for a simple and efficient tool to create icns and icons files for macOS applications. 

## Contact

If you have any questions, suggestions, or feedback, please feel free to use Issues section.

## To do

- [x] ~~App release~~
- [x] ~~Make it compatible with min macOS 13.0~~
- [x] ~~Make it compatible with max macOS 27~~
- [x] ~~Drag & drop design files onto the app window~~
- [x] ~~Add feature to export icons with rounded-corners~~ 
- [x] ~~Add feature to export icons with padding depending on Apple design standards~~
- [x] ~~Add feature to export icons with shadow option~~ 
- [x] ~~Set original icon~~
- [x] ~~Delete PNG file after creation of the individual .icns files~~
- [x] ~~Ask for destination to save files...~~
- [x] ~~Better UI to show switch toggle options~~
- [x] ~~Release major v3~~
- [x] ~~Improve documentation on compiling the project.~~
- [x] ~~Check the latest release on a Intel-based Mac (Rosetta Architecture may help to fix issues for Intel chip).~~
- [x] ~~Add preview for changed options~~
- [x] ~~Destination path dialog~~
- [x] ~~File name issue. When there is blank space in filename, the process fails. `code solid.svg` - failed. `code-solid.svg` - success~~
- [x] ~~Fill the background with a color or a pattern~~
- [x] ~~Quit app when clicked close button~~
- [x] ~~Disable automatic window tabbing for Cmd+N~~
- [x] ~~Fix Cmd+N to open fresh window instead of inheriting state~~
- [x] ~~Add localization system with language selector~~
- [x] ~~Update the UI design to make it more modern and user-friendly~~
- [x] ~~Preserve PNG alpha in .icns and .iconset export~~
- [x] ~~Unify image preview in both .icns and .iconset tabs.~~
- [x] ~~Add Sparkle updater system.~~

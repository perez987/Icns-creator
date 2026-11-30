#!/bin/zsh
# Builds a signed, notarized DMG of Icns creator that opens without Gatekeeper warnings
# on any Mac:
#   <repo>/Distribute/Icns.creator-<version>.dmg
# Then publish.sh uploads it to a GitHub Release and updates the Sparkle feed (appcast.xml).
#
# Usage:
#   ./Scripts/release.sh                    full run: archive, export, notarize app, DMG
#   DMG_ONLY=1 ./Scripts/release.sh         reuse the app already notarized in the cache
#                                                 and only rebuild, sign and notarize the DMG
#   ALLOW_DiRTY=1 ./Scripts/release.sh      build even with uncommitted changes (test DMG only: 
#                                                `publish.sh` refuses to publish it)
#   DMG_TOOL=node ./Scripts/release.sh      choose how the DMG is made (see below)
#
# DMG_TOOL:
#   DMG_TOOL=appdmg ./Scripts/release.sh (default) → appdmg (npm) with our own window design (see below);
#   writes the window layout (.DS_Store) directly, without scripting Finder, so it works well on Tahoe on Intel
#   DMG_TOOL=node ./Scripts/release.sh → sindresorhus' create-dmg (npm) with its own standard design
#
# Window design (appdmg): the background picture is transparent apart from the arrow, so
# Finder's own window colour shows and the window follows Light and Dark mode. The arrow (curved,
# tapered, grey gradient, as in the About This Hack DMG) is drawn by Scripts/dmg-arrow.swift into
# Xcode-project/Backgrounds/background.png and background@2x.png, which are kept in the
# repository. After changing the window layout below, make them again with:
#   ./release.sh backgrounds        only redraws the two backgrounds, builds nothing
#
# Needs, all kept OUT of this repository:
#   - a "Developer ID Application" certificate (team ER43ZD2S4U) in the login keychain
#   - notarization credentials stored once in the keychain (the app-specific password is typed
#     at the prompt, never written in a file):
#       xcrun notarytool store-credentials "notary-profile" --apple-id <your Apple ID> --team-id ER43ZD2S4U
#   - the DMG tool: npm install -g appdmg   (or npm install -g create-dmg for DMG_TOOL=node)
#
# Before each release raise MARKETING_VERSION (e.g. 4.1.0) and CURRENT_PROJECT_VERSION
# (e.g. 0410) in the project: Sparkle compares the build number.

# This script uses zsh syntax. If it was started with "sh release.sh" or "bash release.sh",
# run it again under zsh.
[ -n "${ZSH_VERSION:-}" ] || exec /bin/zsh "$0" "$@"

set -euo pipefail

SCRIPT_DIR="${0:A:h}"                 # .../Icns-creator/Scripts
REPO_ROOT="${SCRIPT_DIR:h}"           # .../Icns-creator (git repository root)
XCODE_DIR="$REPO_ROOT/Xcode-project"  # where "Icns creator.xcodeproj" lives
PROJECT="$XCODE_DIR/Icns creator.xcodeproj"
SCHEME="icns creator"                 # shared scheme name (lowercase "i")
TARGET="Icns creator"                 # app target name
APP="Icns creator"                    # PRODUCT_NAME: the .app and the DMG volume name
ASSET_BASE="Icns.creator"             # DMG file name used by earlier releases (no spaces)
ARCHIVE_NAME="IcnsCreator"            # archive/zip names in the cache (no spaces)
TEAM=ER43ZD2S4U
IDENTITY="Developer ID Application"
NOTARY_PROFILE=notary-profile
# Built outside the repository and outside synced folders (iCloud/Dropbox add extended
# attributes that make code signing fail).
WORK="$HOME/Library/Caches/IcnsCreatorRelease"
DIST="$REPO_ROOT/Distribute"
APP_PATH="$WORK/export/$APP.app"
DMG_TOOL="${DMG_TOOL:-appdmg}"
DMG_ONLY="${DMG_ONLY:-0}"

# DMG window layout, in points; icon x/y are icon centres measured from the top left.
# Icons sit high so that with Finder's path bar shown the icons and their names still fit.
WIN_W=600 WIN_H=320 ICON_SIZE=128 ICON_Y=105 APP_X=150 LINK_X=450
BG_DIR="$XCODE_DIR/Backgrounds"
BG="$BG_DIR/background.png"; BG2="$BG_DIR/background@2x.png"
# The backgrounds cover just the top of the window (ICON_Y + 60 points) so they never add
# scrolling. The arrow runs between the icons at icon height.
BG_H=$(( ICON_Y + 60 )) ARROW_GAP=$(( ICON_SIZE / 2 + 30 ))

draw_backgrounds() {
  mkdir -p "$BG_DIR"
  local scale out
  for scale in 1 2; do
    out="$BG"; (( scale == 2 )) && out="$BG2"
    xcrun swift "$SCRIPT_DIR/dmg-arrow.swift" "$out" $WIN_W $BG_H \
      $(( APP_X + ARROW_GAP )) $(( LINK_X - ARROW_GAP )) $ICON_Y $scale
  done
}

if [[ "${1:-}" == backgrounds ]]; then
  draw_backgrounds
  echo "==> Drew $BG and $BG2"
  exit 0
fi

# --- Checks ---------------------------------------------------------------------------------
security find-identity -v -p codesigning | grep -q "$IDENTITY" \
  || { echo "No \"$IDENTITY\" certificate in the keychain."; exit 1; }

# Finds the DMG tool before the long build, so a missing tool fails at once.
case "$DMG_TOOL" in
  appdmg)
    # A global appdmg, or the copy that the npm create-dmg already brings with it.
    APPDMG=()
    if command -v appdmg >/dev/null; then
      APPDMG=("$(command -v appdmg)")
    elif command -v npm >/dev/null; then
      npm_root="$(npm root -g 2>/dev/null)"
      for js in "$npm_root/appdmg/bin/appdmg.js" "$npm_root/create-dmg/node_modules/appdmg/bin/appdmg.js"; do
        if [[ -f "$js" ]]; then APPDMG=(node "$js"); break; fi
      done
    fi
    (( ${#APPDMG} )) || { echo "appdmg is missing: npm install -g appdmg"; exit 1; }
    ;;
  node)
    command -v create-dmg >/dev/null \
      || { echo "The npm create-dmg is missing: npm install -g create-dmg"; exit 1; }
    ;;
  *) echo "Unknown DMG_TOOL=$DMG_TOOL (use appdmg or node)"; exit 1 ;;
esac

# Submits a file to Apple's notary service and fails if it isn't accepted.
notarize() {
  local file=$1 out id
  out=$(xcrun notarytool submit "$file" --keychain-profile "$NOTARY_PROFILE" --wait --output-format json) || true
  print -r -- "$out"
  if ! print -r -- "$out" | grep -q '"status" *: *"Accepted"'; then
    id=$(print -r -- "$out" | sed -n 's/.*"id" *: *"\([^"]*\)".*/\1/p' | head -1)
    echo "Notarization failed for $file"
    [[ -n "$id" ]] && xcrun notarytool log "$id" --keychain-profile "$NOTARY_PROFILE"
    exit 1
  fi
}

# Reads a build setting of the app target only.
# xcodebuild quotes target names with spaces: Build settings for action build and target "Icns creator":
setting() {
  print -r -- "$settings" | awk -F' = ' -v key="$1" -v target="$TARGET" '
    { sub(/\r$/, "") }
    /^Build settings for action / {
      name = $0; sub(/.* and target /, "", name); sub(/:[ \t]*$/, "", name); gsub(/"/, "", name)
      inapp = (name == target); next
    }
    inapp { k = $1; gsub(/^[ \t]+|[ \t]+$/, "", k); if (k == key) { print $2; exit } }'
}

# --- Version --------------------------------------------------------------------------------
settings=$(xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release -showBuildSettings 2>&1) \
  || { print -r -- "$settings"; echo "xcodebuild -showBuildSettings failed"; exit 1; }
VERSION=$(setting MARKETING_VERSION)
BUILD=$(setting CURRENT_PROJECT_VERSION)
[[ -n "$VERSION" && -n "$BUILD" ]] || { print -r -- "$settings" | grep -E "^Build settings for action|MARKETING_VERSION|CURRENT_PROJECT_VERSION" | head -10
     echo "Couldn't read the version from $PROJECT"; exit 1; }
echo "==> $APP $VERSION ($BUILD), DMG made with $DMG_TOOL"
mkdir -p "$WORK" "$DIST"

if [[ "$DMG_ONLY" == 1 ]]; then
  # --- Reuse the app from the last full run ---------------------------------------------------
  [[ -d "$APP_PATH" ]] || { echo "No $APP_PATH: run once without DMG_ONLY=1."; exit 1; }
  built=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$APP_PATH/Contents/Info.plist")
  [[ "$built" == "$BUILD" ]] \
    || { echo "The cached app is build $built, the project is $BUILD: run without DMG_ONLY=1."; exit 1; }
  xcrun stapler validate "$APP_PATH" >/dev/null \
    || { echo "The cached app isn't notarized: run without DMG_ONLY=1."; exit 1; }
  echo "==> Reusing the notarized app in $APP_PATH"
else
  rm -rf "$WORK/export" "$WORK/$ARCHIVE_NAME.xcarchive" "$WORK/$ARCHIVE_NAME.zip"

  # --- Archive and export -------------------------------------------------------------------
  echo "==> Archiving a Release build"
  # DerivedData is kept between runs: publish.sh uses Sparkle's sign_update from it.
  xcodebuild archive -quiet \
    -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
    -destination "generic/platform=macOS" \
    -archivePath "$WORK/$ARCHIVE_NAME.xcarchive" -derivedDataPath "$WORK/DerivedData" \
    CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$IDENTITY" DEVELOPMENT_TEAM="$TEAM"

  echo "==> Exporting, signed with Developer ID"
  cat > "$WORK/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>developer-id</string>
  <key>teamID</key><string>$TEAM</string>
  <key>signingStyle</key><string>manual</string>
  <key>signingCertificate</key><string>$IDENTITY</string>
</dict>
</plist>
PLIST
  xcodebuild -exportArchive -quiet \
    -archivePath "$WORK/$ARCHIVE_NAME.xcarchive" \
    -exportOptionsPlist "$WORK/ExportOptions.plist" \
    -exportPath "$WORK/export"
  [[ -d "$APP_PATH" ]] || { echo "The export didn't produce $APP_PATH"; exit 1; }
  codesign --verify --deep --strict --verbose=2 "$APP_PATH"

  # --- Notarize the app ---------------------------------------------------------------------
  echo "==> Notarizing the app"
  ditto -c -k --keepParent "$APP_PATH" "$WORK/$ARCHIVE_NAME.zip"
  notarize "$WORK/$ARCHIVE_NAME.zip"
  xcrun stapler staple "$APP_PATH"
fi

# --- DMG ------------------------------------------------------------------------------------
echo "==> Building the DMG"
DMG="$DIST/$ASSET_BASE-$VERSION.dmg"
rm -f "$DMG"

if [[ "$DMG_TOOL" == appdmg ]]; then
  # The backgrounds in the repository must match the window layout above.
  for f in "$BG" "$BG2"; do
    [[ -f "$f" ]] || { echo "Missing $f: run ./release.sh backgrounds"; exit 1; }
  done
  w=$(sips -g pixelWidth "$BG" | awk '/pixelWidth/ {print $2}')
  h=$(sips -g pixelHeight "$BG" | awk '/pixelHeight/ {print $2}')
  [[ "$w" == "$WIN_W" && "$h" == "$BG_H" ]] \
    || { echo "$BG is ${w}x${h}, the layout needs ${WIN_W}x${BG_H}: run ./release.sh backgrounds"; exit 1; }
fi

case "$DMG_TOOL" in
  appdmg)
    # Icons even about the middle of the window and level with the arrow (see WIN_W etc.).
    # appdmg picks up background@2x.png next to background.png for Retina displays.
    cat > "$WORK/appdmg.json" <<JSON
{
  "title": "$APP",
  "background": "$BG",
  "icon-size": $ICON_SIZE,
  "window": { "size": { "width": $WIN_W, "height": $WIN_H } },
  "format": "UDZO",
  "contents": [
    { "x": $APP_X, "y": $ICON_Y, "type": "file", "path": "$APP_PATH" },
    { "x": $LINK_X, "y": $ICON_Y, "type": "link", "path": "/Applications" }
  ]
}
JSON
    "${APPDMG[@]}" "$WORK/appdmg.json" "$DMG"
    ;;
  node)
    # Its own design (app icon on a disk image, standard background). We sign the DMG below.
    rm -rf "$WORK/node-dmg"
    mkdir -p "$WORK/node-dmg"
    create-dmg "$APP_PATH" "$WORK/node-dmg" --overwrite --no-code-sign --dmg-title="$APP"
    made=("$WORK"/node-dmg/*.dmg(N))
    (( ${#made} == 1 )) || { echo "create-dmg didn't leave one DMG in $WORK/node-dmg"; exit 1; }
    mv "$made[1]" "$DMG"
    ;;
esac
[[ -f "$DMG" ]] || { echo "No DMG was made at $DMG"; exit 1; }

echo "==> Signing and notarizing the DMG"
codesign --force --sign "$IDENTITY" --timestamp "$DMG"
notarize "$DMG"
xcrun stapler staple "$DMG"

echo "==> What Gatekeeper will say on another Mac"
spctl --assess --type open --context context:primary-signature --verbose=2 "$DMG"
spctl --assess --type execute --verbose=2 "$APP_PATH"
echo "==> Done: $DMG"
echo "    Next: RELEASE_NOTES=\$'Sparkle updater with Check for Updates... (Cmd+U)\\nScripts to automate release and DMG publication' ./publish.sh"

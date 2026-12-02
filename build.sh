#!/bin/bash
# Builds Ascii World and packages it as "Ascii World.dmg". Run on macOS 13 or later.
set -euo pipefail
cd "$(dirname "$0")"

NAME="Ascii World"
VERSION="$(tr -d '[:space:]' < VERSION)"
if [[ ! "$VERSION" =~ ^[0-9]+(\.[0-9]+)*(-beta\.[1-9][0-9]*)?$ ]]; then
  echo "VERSION must look like 1.2.0 or 1.2.0-beta.1" >&2
  exit 1
fi
BASE_VERSION="${VERSION%%-beta.*}"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
APP="$WORK/dmg/$NAME.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$WORK/AppIcon.iconset"

echo "Compiling (Apple silicon and Intel)..."
GUI="${GUI:-1}"
[[ "$GUI" == "0" || "$GUI" == "1" ]] || { echo "GUI must be 0 or 1" >&2; exit 1; }
if [[ "$GUI" == "1" ]]; then
  cp previews/*.gif "$APP/Contents/Resources/"
fi
for ARCH in arm64 x86_64; do
  if [[ "$GUI" == "1" ]]; then
    swiftc -O -target "$ARCH-apple-macos13.0" -D CONTROL_PANEL main.swift control-panel.swift updater.swift -o "$WORK/AsciiWorld-$ARCH"
  else
    swiftc -O -target "$ARCH-apple-macos13.0" main.swift updater.swift -o "$WORK/AsciiWorld-$ARCH"
  fi
done
lipo -create "$WORK/AsciiWorld-arm64" "$WORK/AsciiWorld-x86_64" \
  -output "$APP/Contents/MacOS/AsciiWorld"

echo "Making the icon..."
for SIZE in 16 32 128 256 512; do
  sips -z $SIZE $SIZE icon.png --out "$WORK/AppIcon.iconset/icon_${SIZE}x${SIZE}.png" >/dev/null
  sips -z $((SIZE * 2)) $((SIZE * 2)) icon.png --out "$WORK/AppIcon.iconset/icon_${SIZE}x${SIZE}@2x.png" >/dev/null
done
iconutil -c icns "$WORK/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>AsciiWorld</string>
<key>CFBundleIdentifier</key><string>local.asciiworld</string>
<key>CFBundleName</key><string>Ascii World</string>
<key>CFBundleDisplayName</key><string>Ascii World</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$BASE_VERSION</string>
<key>CFBundleVersion</key><string>$BASE_VERSION</string>
<key>AsciiWorldReleaseVersion</key><string>$VERSION</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP"

echo "Creating the disk image..."
ln -s /Applications "$WORK/dmg/Applications"
hdiutil create -volname "$NAME" -srcfolder "$WORK/dmg" -ov -format UDZO "$NAME.dmg" >/dev/null
echo "Done: $PWD/$NAME.dmg"
if [[ -z "${NO_OPEN:-}" ]]; then
  open "$NAME.dmg"
fi
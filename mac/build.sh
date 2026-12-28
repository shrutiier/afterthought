#!/bin/sh
# Builds afterthought.app into ~/Applications. Run again after changing index.html or server.js.
# Your pages are kept in ~/Library/Application Support/afterthought, never inside the app, so rebuilding is safe.
set -e
cd "$(dirname "$0")"
APP="${1:-$HOME/Applications/afterthought.app}" # release.sh builds elsewhere
VERSION="$(sed -n 's/^## \([0-9.]*\).*/\1/p' ../CHANGELOG.md | head -1)" # the newest entry names the version
DATA="$HOME/Library/Application Support/afterthought"
TMP="$(mktemp -d)"

echo "Building icon…"
swift icon.swift "$TMP/icon.png"
mkdir "$TMP/icon.iconset"
for s in 16 32 128 256 512; do
  sips -z $s $s "$TMP/icon.png" --out "$TMP/icon.iconset/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$TMP/icon.png" --out "$TMP/icon.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$TMP/icon.iconset" -o "$TMP/afterthought.icns"

echo "Compiling…"
# Apple silicon, back to macOS 12
swiftc -O -target arm64-apple-macos12.0 main.swift -o "$TMP/afterthought" -framework AppKit -framework WebKit

echo "Assembling $APP…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$TMP/afterthought" "$APP/Contents/MacOS/afterthought"
cp "$TMP/afterthought.icns" "$APP/Contents/Resources/"
cp ../server.js ../update.js ../index.html ../CHANGELOG.md "$APP/Contents/Resources/"
cp -R ../fonts "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>afterthought</string>
  <key>CFBundleDisplayName</key><string>afterthought</string>
  <key>CFBundleIdentifier</key><string>local.afterthought.journal</string>
  <key>CFBundleExecutable</key><string>afterthought</string>
  <key>CFBundleIconFile</key><string>afterthought</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>Your pages stay on this Mac.</string>
  <key>NSMicrophoneUsageDescription</key><string>afterthought uses the microphone when you tap the mic to dictate a page.</string>
  <key>NSSpeechRecognitionUsageDescription</key><string>afterthought turns what you say into text for your page.</string>
  <key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
</dict></plist>
PLIST
codesign --force --deep -s - "$APP" 2>/dev/null

# First build only: bring over the pages written in the browser version.
mkdir -p "$DATA"
if [ ! -f "$DATA/entries.json" ] && [ -f ../entries.json ]; then
  cp ../entries.json "$DATA/entries.json"
  echo "Copied your existing pages to $DATA"
fi
rm -rf "$TMP"
echo "Done: $APP"

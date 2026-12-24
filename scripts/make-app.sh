#!/bin/bash
# Builds, creates and signs TrackpadPad.app in the project folder.
# With a local certificate: SIGN_ID="Certificate name" scripts/make-app.sh
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --product TrackpadPad

APP=TrackpadPad.app
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/TrackpadPad" "$APP/Contents/MacOS/"
cp assets/AppIcon.icns "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>TrackpadPad</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIdentifier</key><string>local.trackpadpad</string>
    <key>CFBundleName</key><string>TrackpadPad</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
codesign --force -s "${SIGN_ID:--}" "$APP"
echo "Created $PWD/$APP"

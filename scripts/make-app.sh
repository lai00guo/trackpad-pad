#!/bin/bash
# Compila, crea e firma TrackpadPad.app nella cartella del progetto.
# Con un certificato locale: SIGN_ID="Nome certificato" scripts/make-app.sh
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --product TrackpadPad

APP=TrackpadPad.app
mkdir -p "$APP/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/TrackpadPad" "$APP/Contents/MacOS/"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>TrackpadPad</string>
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
echo "Creata $PWD/$APP"

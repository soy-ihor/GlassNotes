#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP="build/GlassNotes.app"
WIDGET="$APP/Contents/PlugIns/GlassNotesWidget.appex"
TARGET="arm64-apple-macos26.0"
rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$WIDGET/Contents/MacOS"

swiftc -O -swift-version 5 -target "$TARGET" Shared/*.swift App/*.swift -o "$APP/Contents/MacOS/GlassNotes"
swiftc -O -swift-version 5 -target "$TARGET" -parse-as-library -application-extension -Xlinker -e -Xlinker _NSExtensionMain \
    Shared/*.swift Widget/*.swift -o "$WIDGET/Contents/MacOS/GlassNotesWidget"
swift Tools/make-icon.swift build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"

cp Support/App-Info.plist "$APP/Contents/Info.plist"
cp Support/Widget-Info.plist "$WIDGET/Contents/Info.plist"
codesign --force --sign - --entitlements Support/Widget.entitlements "$WIDGET"
codesign --force --sign - "$APP"
echo "Built $APP"

case "${1:-}" in
install)
    pkill -x GlassNotes || true
    pkill -x GlassNotesWidget || true
    rm -rf /Applications/GlassNotes.app
    cp -R "$APP" /Applications/
    open /Applications/GlassNotes.app
    echo "Installed to /Applications/GlassNotes.app"
    ;;
dist)
    mkdir -p "build/GlassNotes"
    cp -R "$APP" "build/GlassNotes/"
    cp INSTALL.txt "build/GlassNotes/How to install.txt"
    ditto -c -k --keepParent "build/GlassNotes" build/GlassNotes.zip
    echo "Packed build/GlassNotes.zip"
    ;;
esac

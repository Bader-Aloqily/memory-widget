#!/bin/bash
# Builds "Memory Widget.app" into ~/Applications.
#   ./build.sh            build, install and open it
#   ./build.sh --login    same, and start it automatically at every login
#   ./build.sh --dist     build a universal (Apple silicon + Intel) zip in dist/ only
set -e
cd "$(dirname "$0")"

write_plist() {
  mkdir -p "$1/Contents/MacOS"
  cat > "$1/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Memory Widget</string>
<key>CFBundleIdentifier</key><string>com.memorywidget.app</string>
<key>CFBundleExecutable</key><string>MemoryWidget</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PL
}

if [ "$1" = "--dist" ]; then
  rm -rf dist && mkdir -p dist
  APP="dist/Memory Widget.app"
  write_plist "$APP"
  swiftc -O -parse-as-library -target arm64-apple-macos13 main.swift -o dist/mw-arm64
  swiftc -O -parse-as-library -target x86_64-apple-macos13 main.swift -o dist/mw-x86_64
  lipo -create dist/mw-arm64 dist/mw-x86_64 -output "$APP/Contents/MacOS/MemoryWidget"
  rm dist/mw-arm64 dist/mw-x86_64
  codesign --force -s - "$APP"
  (cd dist && ditto -c -k --keepParent "Memory Widget.app" MemoryWidget.zip)
  echo "built: dist/MemoryWidget.zip"
  exit 0
fi

APP="$HOME/Applications/Memory Widget.app"
write_plist "$APP"
swiftc -O -parse-as-library main.swift -o "$APP/Contents/MacOS/MemoryWidget"
codesign --force -s - "$APP"
echo "installed: $APP"
[ "$1" = "--login" ] && "$APP/Contents/MacOS/MemoryWidget" --enable-login && echo "starts at login: yes"
open "$APP"

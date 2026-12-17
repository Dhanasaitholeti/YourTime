#!/bin/zsh
# Builds YourTime.app next to this script.
set -e
cd "$(dirname "$0")"

APP=YourTime.app
rm -rf "$APP" build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/YourTime.iconset

# Icon
for s in 16 32 128 256 512; do
  swift make_icon.swift build/YourTime.iconset/icon_${s}x${s}.png $s
  swift make_icon.swift build/YourTime.iconset/icon_${s}x${s}@2x.png $((s * 2))
done
iconutil -c icns build/YourTime.iconset -o "$APP/Contents/Resources/YourTime.icns"

# Binary
swiftc -O -swift-version 5 -parse-as-library -target arm64-apple-macos14 \
  Sources/*.swift -o "$APP/Contents/MacOS/YourTime"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>YourTime</string>
  <key>CFBundleDisplayName</key><string>YourTime</string>
  <key>CFBundleIdentifier</key><string>local.minimal.yourtime</string>
  <key>CFBundleExecutable</key><string>YourTime</string>
  <key>CFBundleIconFile</key><string>YourTime</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
EOF

codesign --force --sign - "$APP"
rm -rf build
echo "Built $APP"

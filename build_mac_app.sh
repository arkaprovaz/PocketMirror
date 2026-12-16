#!/bin/bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DIR"

APP_NAME="PocketMirror"
APP_BUNDLE="${APP_NAME}.app"
TARGET_OS="arm64-apple-macosx14.0"

echo "Building ${APP_BUNDLE}..."

rm -rf "${APP_BUNDLE}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS" "${APP_BUNDLE}/Contents/Resources"

# 1. Generate app icon (.icns)
swift -module-cache-path /tmp/swift-module-cache Scripts/make_icon.swift "${APP_BUNDLE}/Contents/Resources/${APP_NAME}.icns"

# 2. Compile Swift sources (optimized for size)
swiftc -Osize -whole-module-optimization -parse-as-library \
    -disable-sandbox \
    -Xlinker -dead_strip \
    -target "${TARGET_OS}" \
    -module-cache-path /tmp/swift-module-cache \
    Sources/PocketMirror/Models/*.swift \
    Sources/PocketMirror/Services/*.swift \
    Sources/PocketMirror/Views/*.swift \
    Sources/PocketMirror/App/*.swift \
    -o "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}" \
    -framework SwiftUI \
    -framework AppKit \
    -framework AVFoundation \
    -framework CoreMedia \
    -framework CoreVideo \
    -framework CoreImage \
    -framework Carbon \
    -framework ServiceManagement

strip "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"
echo -n "APPL????" > "${APP_BUNDLE}/Contents/PkgInfo"

# 3. Write Info.plist
cat << 'EOF' > "${APP_BUNDLE}/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>PocketMirror</string>
    <key>CFBundleIdentifier</key>
    <string>com.arkaprova.PocketMirror</string>
    <key>CFBundleName</key>
    <string>PocketMirror</string>
    <key>CFBundleDisplayName</key>
    <string>PocketMirror</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleIconFile</key>
    <string>PocketMirror.icns</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSCameraUsageDescription</key>
    <string>PocketMirror uses your camera to show a quick live mirror preview in your menu bar or floating window.</string>
    <key>NSMicrophoneUsageDescription</key>
    <string>PocketMirror uses your microphone for the optional Mic Check level meter before you join calls.</string>
</dict>
</plist>
EOF

# 4. Ad-hoc codesign with entitlements
cat << 'EOF' > /tmp/pocketmirror.entitlements
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.device.camera</key>
    <true/>
    <key>com.apple.security.device.audio-input</key>
    <true/>
</dict>
</plist>
EOF

codesign --force --deep --sign - --entitlements /tmp/pocketmirror.entitlements "${APP_BUNDLE}"
rm -f /tmp/pocketmirror.entitlements
touch "${APP_BUNDLE}"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f -R "${APP_BUNDLE}" 2>/dev/null || true

echo "Built ${APP_BUNDLE} successfully!"

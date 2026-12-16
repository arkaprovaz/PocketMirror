#!/bin/bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DIR"

APP_NAME="PocketMirror"
APP_BUNDLE="${APP_NAME}.app"
TARGET_OS="arm64-apple-macosx14.0"

echo "Building ${APP_BUNDLE}..."

rm -rf "${APP_BUNDLE}" "${APP_NAME}.dmg" /tmp/pocketmirror_dmg_staging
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

# 5. Create drag-and-drop DMG installer with security instructions
DMG_STAGING="/tmp/pocketmirror_dmg_staging"
rm -rf "${DMG_STAGING}"
mkdir -p "${DMG_STAGING}"
cp -R "${APP_BUNDLE}" "${DMG_STAGING}/"
ln -s /Applications "${DMG_STAGING}/Applications"

cat << 'EOF' > "${DMG_STAGING}/How to Open (Security Guide).txt"
============================================================
  PocketMirror — Quick Install & First Launch Guide
============================================================

1. INSTALL
   Drag "PocketMirror.app" onto the "Applications" folder shortcut
   in this window.

2. ALLOW IN macOS SECURITY (First Launch Only)
   Because PocketMirror is 100% free and ad-hoc signed (not notarized
   with a paid Apple Developer account), macOS Gatekeeper may block
   the first launch. Choose either method below:

   Option A — System Settings (No Terminal)
   ----------------------------------------
   1. Open /Applications/PocketMirror.app once and dismiss the warning.
   2. Open System Settings -> Privacy & Security.
   3. Scroll down to the "Security" section and click "Open Anyway"
      next to PocketMirror.
   4. Authenticate with Touch ID or your password and click "Open".

   Option B — Terminal (1-Line Command)
   ------------------------------------
   After dragging PocketMirror.app into Applications, run:

       xattr -cr /Applications/PocketMirror.app

   Then double-click PocketMirror.app in Applications to launch.

3. USING POCKETMIRROR
   - Look for the Hand Mirror icon in the top-right macOS menu bar
     (or press Cmd + Shift + M, or hover/click your MacBook notch).
   - Allow Camera permission when prompted (and Microphone if you
     turn on Mic Check).
EOF

hdiutil create -volname "${APP_NAME}" -srcfolder "${DMG_STAGING}" -ov -format UDZO -imagekey zlib-level=9 "${APP_NAME}.dmg" > /dev/null
rm -rf "${DMG_STAGING}"

echo "Built ${APP_BUNDLE} ($(du -sh "${APP_BUNDLE}" | cut -f1)) and ${APP_NAME}.dmg ($(du -sh "${APP_NAME}.dmg" | cut -f1)) successfully!"

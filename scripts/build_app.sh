#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

CONFIGURATION="${1:-release}"
echo "==> Building OmniVaultX (${CONFIGURATION})..."
cd "${PROJECT_DIR}"
swift build --build-system native -c "${CONFIGURATION}" --disable-sandbox --sdk /Library/Developer/CommandLineTools/SDKs/MacOSX15.2.sdk

BUILD_BIN="${PROJECT_DIR}/.build/${CONFIGURATION}/OmniVaultX"
if [[ ! -f "${BUILD_BIN}" ]] && [[ -f "${PROJECT_DIR}/.build/arm64-apple-macosx/${CONFIGURATION}/OmniVaultX" ]]; then
    BUILD_BIN="${PROJECT_DIR}/.build/arm64-apple-macosx/${CONFIGURATION}/OmniVaultX"
fi

APP_BUNDLE="${PROJECT_DIR}/OmniVaultX.app"
CONTENTS="${APP_BUNDLE}/Contents"
MACOS="${CONTENTS}/MacOS"
RESOURCES="${CONTENTS}/Resources"

echo "==> Packaging into ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS}" "${RESOURCES}"

cp "${BUILD_BIN}" "${MACOS}/OmniVaultX"
chmod +x "${MACOS}/OmniVaultX"

if [[ -f "${PROJECT_DIR}/AppIcon.icns" ]]; then
    cp "${PROJECT_DIR}/AppIcon.icns" "${RESOURCES}/AppIcon.icns"
fi

if [[ -d "${PROJECT_DIR}/Resources" ]]; then
    cp -R "${PROJECT_DIR}/Resources/" "${RESOURCES}/"
fi

if [[ -d "${PROJECT_DIR}/Templates" ]]; then
    cp -R "${PROJECT_DIR}/Templates" "${RESOURCES}/"
fi

cat << 'EOF' > "${CONTENTS}/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>OmniVaultX</string>
    <key>CFBundleIdentifier</key>
    <string>com.aicomic.omnivaultx</string>
    <key>CFBundleName</key>
    <string>OmniVaultX</string>
    <key>CFBundleDisplayName</key>
    <string>OmniVaultX</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1</string>
    <key>CFBundleVersion</key>
    <string>0.1</string>
    <key>NSHumanReadableCopyright</key>
    <string>© 2026 Daniel Wieser</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon.icns</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
EOF

codesign --force --deep --sign - "${APP_BUNDLE}" >/dev/null 2>&1 || true

echo "==> Successfully created ${APP_BUNDLE}"

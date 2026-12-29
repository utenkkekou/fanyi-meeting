#!/usr/bin/env bash
#
# Build the SwiftPM executable and assemble it into a proper .app bundle so that
# macOS grants it TCC permissions (screen recording / audio capture) and persists
# them across launches. Ad-hoc code-signed for local development.
#
# Usage: Scripts/make_app.sh [debug|release]   (default: debug)
#
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-debug}"
APP_NAME="FanyiMeeting"
APP_DIR=".build/${APP_NAME}.app"

echo "▶︎ swift build (${CONFIG})…"
swift build -c "${CONFIG}"

BIN_PATH="$(swift build -c "${CONFIG}" --show-bin-path)"

echo "▶︎ assembling ${APP_DIR}…"
rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}/Contents/MacOS" "${APP_DIR}/Contents/Resources"
cp "${BIN_PATH}/${APP_NAME}" "${APP_DIR}/Contents/MacOS/${APP_NAME}"
cp "Resources/Info.plist" "${APP_DIR}/Contents/Info.plist"

echo "▶︎ codesign (ad-hoc)…"
codesign --force --sign - \
	--entitlements "Resources/${APP_NAME}.entitlements" \
	"${APP_DIR}"

echo "✅ Built ${APP_DIR}"
echo "   启动:  open \"${APP_DIR}\""
echo "   (菜单栏会出现「译」图标；首次采集音频时系统会弹权限请求)"

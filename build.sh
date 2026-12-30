#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_BUNDLE="${ROOT_DIR}/build/Keyboard Battery.app"

rm -rf "${ROOT_DIR}/build"
mkdir -p "${APP_BUNDLE}/Contents/MacOS"

swiftc -O -target arm64-apple-macos13.0 \
    "${ROOT_DIR}/Sources/main.swift" \
    -framework AppKit -framework IOKit \
    -o "${APP_BUNDLE}/Contents/MacOS/KeyboardBattery"

cp "${ROOT_DIR}/Info.plist" "${APP_BUNDLE}/Contents/Info.plist"
codesign --force --deep --sign - "${APP_BUNDLE}"

echo "Built: ${APP_BUNDLE}"
echo "To install: cp -R \"${APP_BUNDLE}\" \"/Applications/Keyboard Battery.app\""

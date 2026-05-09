#!/bin/bash
set -euo pipefail

APP_NAME="Subvocal"
BUILD_DIR=".build/release"
APP_BUNDLE="${APP_NAME}.app"
CONTENTS="${APP_BUNDLE}/Contents"
MACOS="${CONTENTS}/MacOS"
RESOURCES="${CONTENTS}/Resources"

echo "Building ${APP_NAME}..."
swift build -c release

echo "Creating app bundle..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS}"
mkdir -p "${RESOURCES}"

cp "${BUILD_DIR}/${APP_NAME}" "${MACOS}/${APP_NAME}"
cp Resources/Info.plist "${CONTENTS}/Info.plist"

# Sign with ad-hoc signature + entitlements
codesign --force --sign - --entitlements Resources/Subvocal.entitlements "${APP_BUNDLE}"

echo "Done! Run with: open ${APP_BUNDLE}"

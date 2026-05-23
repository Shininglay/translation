#!/usr/bin/env bash
set -euo pipefail

APP_NAME="PaperLens"
BUILD_DIR="$(pwd)/build"
APP_DIR="$BUILD_DIR/$APP_NAME.app"

swift build -c release

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"

cp ".build/release/$APP_NAME" "$APP_DIR/Contents/MacOS/$APP_NAME"
cp "support/Info.plist" "$APP_DIR/Contents/Info.plist"

echo "Built $APP_DIR"

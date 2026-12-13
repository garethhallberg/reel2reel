#!/bin/zsh
# Builds a Release copy of Reel2Reel and installs it in /Applications.
# Usage: ./scripts/install.sh
set -euo pipefail

cd "$(dirname "$0")/.."
BUILD_DIR="$(mktemp -d)"
trap 'rm -rf "$BUILD_DIR"' EXIT

echo "Building Release (quiet; takes a minute or two)…"
xcodebuild \
  -project Reel2Reel.xcodeproj \
  -scheme Reel2Reel \
  -configuration Release \
  -destination "platform=macOS,arch=$(uname -m)" \
  -derivedDataPath "$BUILD_DIR" \
  -quiet \
  build

APP="$BUILD_DIR/Build/Products/Release/Reel2Reel.app"

# Quit a running copy so it can be replaced.
osascript -e 'tell application "Reel2Reel" to quit' 2>/dev/null || true

rm -rf /Applications/Reel2Reel.app
ditto "$APP" /Applications/Reel2Reel.app
echo "Installed /Applications/Reel2Reel.app"
open /Applications/Reel2Reel.app

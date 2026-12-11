#!/usr/bin/env bash
# Builds a release binary and wraps it in a menu-bar-only .app bundle.
# Usage: scripts/bundle.sh [output-dir]   (default: ./build)
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="${1:-build}"
APP="$OUT/GaugeCluster.app"

# The macOS 27 SDK makes @State a macro, but the standalone Command Line Tools
# don't ship its plugin. Without full Xcode, build against the macOS 26 SDK.
CLT=/Library/Developer/CommandLineTools
if [[ -z "${SDKROOT:-}" && "$(xcode-select -p)" == "$CLT" \
      && ! -e "$CLT/usr/lib/swift/host/plugins/libSwiftUIMacros.dylib" \
      && -d "$CLT/SDKs/MacOSX26.sdk" ]]; then
  export SDKROOT="$CLT/SDKs/MacOSX26.sdk"
fi

swift build -c release --arch arm64 --arch x86_64 2>/dev/null || swift build -c release
BIN="$(swift build -c release --show-bin-path)/GaugeCluster"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/GaugeCluster"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Gauge Cluster</string>
  <key>CFBundleIdentifier</key><string>dev.gaugecluster.app</string>
  <key>CFBundleExecutable</key><string>GaugeCluster</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$APP" >/dev/null
echo "Built $APP"

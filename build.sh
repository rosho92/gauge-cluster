#!/bin/bash
# Builds GaugeCluster.app and GaugeCluster.zip in this folder. Needs Xcode or
# the Command Line Tools (install with: xcode-select --install).
set -euo pipefail
cd "$(dirname "$0")"

VERSION="0.1"

# The macOS 27 SDK makes @State a macro, but the standalone Command Line Tools
# don't ship its plugin. Without full Xcode, build against the macOS 26 SDK.
CLT=/Library/Developer/CommandLineTools
if [[ -z "${SDKROOT:-}" && "$(xcode-select -p)" == "$CLT" \
      && ! -e "$CLT/usr/lib/swift/host/plugins/libSwiftUIMacros.dylib" \
      && -d "$CLT/SDKs/MacOSX26.sdk" ]]; then
  export SDKROOT="$CLT/SDKs/MacOSX26.sdk"
fi

# Universal: Apple silicon + Intel. --show-bin-path needs the same --arch
# flags, because universal builds land in a different folder.
ARCHS=(--arch arm64 --arch x86_64)
swift build -c release "${ARCHS[@]}"
BIN="$(swift build -c release "${ARCHS[@]}" --show-bin-path)/GaugeCluster"

APP="GaugeCluster.app"
ZIP="GaugeCluster.zip"
rm -rf "$APP" "$ZIP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/GaugeCluster"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Gauge Cluster</string>
  <key>CFBundleIdentifier</key><string>dev.gaugecluster.app</string>
  <key>CFBundleExecutable</key><string>GaugeCluster</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
# Ad-hoc signature. Gauge Cluster asks for no macOS permissions, so there is
# nothing for a stable signing certificate to preserve between builds.
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
# Leave out extended attributes: as "._" files they break the signature when
# the zip is opened with a tool other than Finder.
ditto -c -k --norsrc --noextattr --noacl --keepParent "$APP" "$ZIP"
if unzip -l "$ZIP" | grep '/\._' >/dev/null; then echo "Stray ._ files in $ZIP"; exit 1; fi
echo "Built $(pwd)/$APP and $ZIP  (open it with: open $APP)"

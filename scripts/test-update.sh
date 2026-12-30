#!/bin/bash
# End-to-end test of the in-app updater, for CI. In a scratch copy, points the
# updater at a local web server offering version 99.0, runs an installed copy
# of the app with --install-update, and checks it replaced and reopened itself.
# It never talks to GitHub.
set -euo pipefail
cd "$(dirname "$0")/.."
WORK="$(mktemp -d)"
SERVER=""
cleanup() { [[ -z "$SERVER" ]] || kill "$SERVER" 2>/dev/null || true; pkill -f "$WORK/Apps/" || true; }
trap cleanup EXIT

mkdir "$WORK/src" "$WORK/Apps" "$WORK/new"
cp -R Package.swift Sources build.sh "$WORK/src/"
cd "$WORK/src"
CHECKER=Sources/GaugeCluster/Core/UpdateChecker.swift
sed -i '' -e 's#https://api.github.com/repos#http://localhost:8765/api#' \
          -e 's#https://github.com/#http://localhost:8765/#' "$CHECKER"
grep -q 'localhost:8765/api' "$CHECKER"
./build.sh

plist() { /usr/libexec/PlistBuddy -c "$1" "$2/Contents/Info.plist"; }
# Plain http to localhost needs an exception, in this test copy only.
plist "Add :NSAppTransportSecurity:NSAllowsLocalNetworking bool true" GaugeCluster.app
ditto GaugeCluster.app "$WORK/new/GaugeCluster.app"
codesign --force --sign - GaugeCluster.app
ditto GaugeCluster.app "$WORK/Apps/GaugeCluster.app"
plist "Set :CFBundleShortVersionString 99.0" "$WORK/new/GaugeCluster.app"
codesign --force --sign - "$WORK/new/GaugeCluster.app"

R=rosho92/gauge-cluster
mkdir -p "$WORK/www/api/$R/releases" "$WORK/www/$R/releases/download/v99.0"
echo '{"tag_name":"v99.0"}' > "$WORK/www/api/$R/releases/latest"
ditto -c -k --keepParent "$WORK/new/GaugeCluster.app" "$WORK/www/$R/releases/download/v99.0/GaugeCluster.zip"
python3 -m http.server 8765 --bind localhost --directory "$WORK/www" & SERVER=$!
sleep 1

INSTALLED="$WORK/Apps/GaugeCluster.app"
BIN="$INSTALLED/Contents/MacOS/GaugeCluster"
"$BIN" --check-update 98.9  | tee /dev/stderr | grep -q "update available"
"$BIN" --check-update 99.0  | tee /dev/stderr | grep -q "up to date"
"$BIN" --check-update 100.0 | tee /dev/stderr | grep -q "up to date"

# A download that fails its checks must leave the app alone.
GOOD="$WORK/www/$R/releases/download/v99.0/GaugeCluster.zip"
mv "$GOOD" "$WORK/good.zip"
ditto "$WORK/new/GaugeCluster.app" "$WORK/bad/GaugeCluster.app"
plist "Set :CFBundleName Tampered" "$WORK/bad/GaugeCluster.app"
ditto -c -k --keepParent "$WORK/bad/GaugeCluster.app" "$GOOD"
if "$BIN" --install-update; then echo "FAIL: accepted a tampered update"; exit 1; fi
[[ "$(plist "Print :CFBundleShortVersionString" "$INSTALLED")" != 99.0 ]]

mv "$WORK/good.zip" "$GOOD"
open "$INSTALLED" --args --install-update
for _ in $(seq 40); do
  sleep 1
  [[ "$(plist "Print :CFBundleShortVersionString" "$INSTALLED" 2>/dev/null)" == 99.0 ]] || continue
  PID="$(pgrep -f "$BIN" || true)"
  if [[ -n "$PID" ]] && ! ps -o args= -p "$PID" | grep -q -- --install-update; then
    codesign --verify --strict "$INSTALLED"
    echo "PASS: updated to 99.0 and reopened"; exit 0
  fi
done
echo "FAIL: version $(plist "Print :CFBundleShortVersionString" "$INSTALLED"), running: $(pgrep -fl GaugeCluster || echo none)"
exit 1

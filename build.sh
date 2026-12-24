#!/bin/sh
set -eu
cd "$(dirname "$0")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
app="$work/PrepTrack.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc -O -swift-version 5 -parse-as-library -target "$(uname -m)-apple-macosx13.0" $(ls backend/*.swift frontend/*.swift | grep -v Tests.swift) -o "$app/Contents/MacOS/PrepTrack"
cp frontend/Info.plist "$app/Contents/Info.plist"
commit="$(git rev-parse HEAD 2>/dev/null || true)"
[ -z "$commit" ] || plutil -insert PrepTrackCommit -string "$commit" "$app/Contents/Info.plist"
cp frontend/PrepTrack.icns frontend/photo.jpg "$app/Contents/Resources/"
xattr -cr "$app"
codesign --force --sign - "$app"
rm -rf PrepTrack.app
ditto "$app" PrepTrack.app
echo "Built $(pwd)/PrepTrack.app"

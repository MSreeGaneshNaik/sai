#!/bin/sh
set -eu
cd "$(dirname "$0")"
work="$(mktemp -d)"
id="local.preptrack.tests"
trap 'rm -rf "$work"; defaults delete "$id" >/dev/null 2>&1 || true; rm -f "$HOME/Library/Preferences/$id.plist"' EXIT
app="$work/Tests.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
swiftc -swift-version 5 -parse-as-library backend/*.swift -o "$work/tests" &
backend=$!
swiftc -swift-version 5 -parse-as-library -D TESTING $(ls backend/*.swift frontend/*.swift | grep -v backend/Tests.swift) -o "$app/MacOS/PrepTrack"
wait "$backend"
cp frontend/Info.plist "$app/Info.plist"
plutil -replace CFBundleIdentifier -string "$id" "$app/Info.plist"
cp frontend/photo.jpg "$app/Resources/"
"$work/tests"
"$app/MacOS/PrepTrack" -data "$work/data" "$@"
"$app/MacOS/PrepTrack" -data "$work/data" -reopened YES
echo "Screen tests passed."

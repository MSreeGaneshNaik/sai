#!/bin/sh
set -eu
cd "$(dirname "$0")"
work="$(mktemp -d)"
id="local.preptrack.tests"
trap 'rm -rf "$work" "$HOME/Library/WebKit/$id" "$HOME/Library/Caches/$id" "$HOME/Library/Preferences/$id.plist"' EXIT
app="$work/Tests.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
swiftc -swift-version 5 -parse-as-library backend/*.swift -o "$work/tests" &
backend=$!
swiftc -swift-version 5 -parse-as-library -D TESTING backend/Database.swift backend/Api.swift frontend/App.swift frontend/Tests.swift -o "$app/MacOS/PrepTrack"
wait "$backend"
cp frontend/Info.plist "$app/Info.plist"
plutil -replace CFBundleIdentifier -string "$id" "$app/Info.plist"
cp -R frontend/web "$app/Resources/web"
"$work/tests"
"$app/MacOS/PrepTrack" -data "$work/data"
"$app/MacOS/PrepTrack" -data "$work/data" -reopened YES
echo "Page tests passed."

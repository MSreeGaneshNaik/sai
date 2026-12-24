#!/bin/sh
set -eu
cd "$(dirname "$0")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
app="$work/PrepTrack.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
built=""
for arch in ${ARCHS:-arm64 x86_64}; do
  swiftc -O -swift-version 5 -parse-as-library -target "$arch-apple-macosx13.0" backend/Database.swift backend/Api.swift frontend/App.swift -o "$work/$arch"
  built="$built $work/$arch"
done
lipo -create $built -output "$app/Contents/MacOS/PrepTrack"
cp frontend/Info.plist "$app/Contents/Info.plist"
commit="$(git rev-parse HEAD 2>/dev/null || true)"
[ -z "$commit" ] || plutil -insert PrepTrackCommit -string "$commit" "$app/Contents/Info.plist"
cp frontend/PrepTrack.icns "$app/Contents/Resources/PrepTrack.icns"
cp -R frontend/web "$app/Contents/Resources/web"
xattr -cr "$app"
codesign --force --sign - "$app"
rm -rf PrepTrack.app
ditto "$app" PrepTrack.app
mkdir "$work/PrepTrack"
ditto "$app" "$work/PrepTrack/PrepTrack.app"
cp "How to install.txt" "$work/PrepTrack/"
rm -f PrepTrack.zip
ditto -c -k --norsrc --keepParent "$work/PrepTrack" PrepTrack.zip
echo "Built $(pwd)/PrepTrack.app and PrepTrack.zip"

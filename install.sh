#!/bin/bash
set -euo pipefail

REPO="https://github.com/MSreeGaneshNaik/sai.git"
APP="/Applications/PrepTrack.app"
ID="local.preptrack.mac"

say() { printf '\n%s\n' "$*"; }
die() { printf '\n✗ %s\n\n' "$*" >&2; exit 1; }
running() { pgrep -f "PrepTrack.app/Contents/MacOS/PrepTrack" >/dev/null; }

main() {
  [ "$(uname -s)" = "Darwin" ] || die "PrepTrack is a Mac app. Run this on a Mac."
  version="$(sw_vers -productVersion)"
  [ "${version%%.*}" -ge 13 ] || die "PrepTrack needs macOS 13 or later. This Mac has $version."

  if ! xcrun --find swiftc >/dev/null 2>&1; then
    xcode-select --install >/dev/null 2>&1 || true
    die "PrepTrack needs Apple's free Command Line Tools. Finish the install in the window that opened, then run this command again."
  fi

  say "Checking for the latest PrepTrack..."
  export GIT_TERMINAL_PROMPT=0
  latest="$(git ls-remote "$REPO" refs/heads/main | cut -f1)" || true
  [ -n "$latest" ] || die "GitHub could not be reached. Nothing was changed. Try again in a while."
  installed="$(defaults read "$APP/Contents/Info" PrepTrackCommit 2>/dev/null || true)"

  if [ "$installed" = "$latest" ]; then
    say "✓ PrepTrack is up to date."
    open "$APP"
    exit 0
  fi

  work="$(mktemp -d)"
  trap 'rm -rf "$work"' EXIT
  say "Downloading..."
  git clone --quiet --depth 1 --branch main "$REPO" "$work/source" || die "The download failed. Nothing was changed."
  say "Building on this Mac. This takes about a minute..."
  ARCHS="$(uname -m)" "$work/source/build.sh" >"$work/log" 2>&1 || { cat "$work/log" >&2; die "The build failed. Nothing was changed."; }

  if running; then
    say "Closing PrepTrack..."
    osascript -e "tell application id \"$ID\" to quit" >/dev/null 2>&1 || true
    for _ in $(seq 20); do running || break; sleep 0.5; done
    running && die "PrepTrack is still open. Save or close what you are typing, quit PrepTrack, then run this command again."
  fi

  rm -rf "$APP.new"
  ditto "$work/source/PrepTrack.app" "$APP.new" || die "PrepTrack could not be copied to Applications. Run this from an administrator account."
  rm -rf "$APP"
  mv "$APP.new" "$APP"
  open "$APP"
  say "✓ PrepTrack is installed. Your results and profile picture are kept. Run the same command any time to update."
}

main

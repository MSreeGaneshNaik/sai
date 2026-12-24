#!/bin/bash
set -euo pipefail

REPO="https://github.com/MSreeGaneshNaik/sai.git"
APP="/Applications/PrepTrack.app"
ID="local.preptrack.mac"

teal="" red="" dim="" bold="" off=""
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ] && [ "${TERM:-dumb}" != "dumb" ]; then
  teal=$'\033[38;5;37m' red=$'\033[31m' dim=$'\033[2m' bold=$'\033[1m' off=$'\033[0m'
fi
work="" job=""

banner() {
  printf '\n%s' "$teal"
  printf '  %s\n' \
    "┌─┐┬─┐┌─┐┌─┐┌┬┐┬─┐┌─┐┌─┐┬┌─" \
    "├─┘├┬┘├┤ ├─┘ │ ├┬┘├─┤│  ├┴┐" \
    "┴  ┴└─└─┘┴   ┴ ┴└─┴ ┴└─┘┴ ┴"
  printf '%s  %sYour exam performance, clearly tracked.%s\n\n' "$off" "$dim" "$off"
}

done_step() { printf '  %s✓%s %s\n' "$teal" "$off" "$*"; }
finish() { printf '\n  %s%s%s\n  %s%s%s\n\n' "$bold" "$1" "$off" "$dim" "$2" "$off"; }
die() { printf '\n  %s✗ %s%s\n\n' "$red" "$*" "$off" >&2; exit 1; }
clean() {
  [ -z "$job" ] || kill "$job" 2>/dev/null || true
  [ -z "$work" ] || rm -rf "$work"
}

step() {
  local doing="$1" finished="$2" frames=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏) turn=0 status=0 start=$SECONDS
  shift 2
  "$@" >"$work/log" 2>&1 &
  job=$!
  if [ -n "$teal" ]; then
    while kill -0 "$job" 2>/dev/null; do
      printf '\r  %s%s%s %s %s%ss%s' "$teal" "${frames[turn % 10]}" "$off" "$doing" "$dim" "$((SECONDS - start))" "$off"
      turn=$((turn + 1))
      sleep 0.1
    done
    printf '\r\033[K'
  else
    printf '  %s...\n' "$doing"
  fi
  wait "$job" || status=$?
  job=""
  [ "$status" -ne 0 ] || done_step "$finished"
  return "$status"
}

running() { pgrep -f "PrepTrack.app/Contents/MacOS/PrepTrack" >/dev/null; }

main() {
  banner
  [ "$(uname -s)" = "Darwin" ] || die "PrepTrack is a Mac app. Run this on a Mac."
  version="$(sw_vers -productVersion)"
  [ "${version%%.*}" -ge 13 ] || die "PrepTrack needs macOS 13 or later. This Mac has $version."

  if ! xcrun --find swiftc >/dev/null 2>&1; then
    xcode-select --install >/dev/null 2>&1 || true
    die "PrepTrack needs Apple's free Command Line Tools. Finish the install in the window that opened, then run this command again."
  fi

  export GIT_TERMINAL_PROMPT=0
  work="$(mktemp -d)"
  trap clean EXIT
  trap 'die "Stopped. Nothing was changed."' INT
  step "Checking for the latest version" "Checked for the latest version" git ls-remote "$REPO" refs/heads/main || true
  latest="$(grep -oE '^[0-9a-f]{40}' "$work/log" || true)"
  [ -n "$latest" ] || die "GitHub could not be reached. Nothing was changed. Try again in a while."
  installed="$(defaults read "$APP/Contents/Info" PrepTrackCommit 2>/dev/null || true)"

  if [ "$installed" = "$latest" ]; then
    open "$APP"
    finish "PrepTrack is up to date." "Opening it now."
    exit 0
  fi

  step "Downloading the code" "Downloaded the code" git clone --quiet --depth 1 --branch main "$REPO" "$work/source" || die "The download failed. Nothing was changed."
  step "Building the app on this Mac, this can take a minute" "Built the app on this Mac" "$work/source/build.sh" || { cat "$work/log" >&2; die "The build failed. Nothing was changed."; }

  if running; then
    osascript -e "tell application id \"$ID\" to quit" >/dev/null 2>&1 || true
    for _ in $(seq 20); do running || break; sleep 0.5; done
    running && die "PrepTrack is still open. Save or close what you are typing, quit PrepTrack, then run this command again."
  fi

  trap "" INT
  rm -rf "$APP.new"
  ditto "$work/source/PrepTrack.app" "$APP.new" || die "PrepTrack could not be copied to Applications. Run this from an administrator account."
  rm -rf "$APP"
  mv "$APP.new" "$APP"
  done_step "Added it to Applications"
  open "$APP"
  finish "PrepTrack is ready." "Your results and profile picture are kept. Run the same command any time to update."
}

main

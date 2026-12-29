# PrepTrack for Mac

Track your SSC CGL, CHSL and JE mock test results. Everything stays on your own Mac.

## Install or update

Paste this into Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/MSreeGaneshNaik/sai/main/install.sh | bash
```

It downloads the code, builds PrepTrack on your Mac, puts it in Applications and opens it. Run the same command any time to update. If you already have the latest version, it says so and opens the app. Your results and profile picture are kept.

It needs macOS 13 or later and Apple's free Command Line Tools. If those are missing, the command opens Apple's installer. Run the command again when that finishes.

## Dark mode

Click the half-filled circle next to the exam name and choose Match Mac, Light or Dark. PrepTrack remembers your choice.

## Uninstall

Quit PrepTrack and drag it from Applications to the Trash. Your results stay on your Mac until you delete `~/Library/Application Support/PrepTrack`.

## Folders

- `frontend/` is the window, the screens and the icon, written in SwiftUI.
- `backend/` is the exam rules, the checks on what you type and the SQLite database code.

To change the profile picture, click My Profile, then Change picture. The app logo stays the same.

Results are saved in `~/Library/Application Support/PrepTrack`. Copy that folder to back them up, and put the copy back in the same place to restore them.

## Rebuild after changing the code

    ./build.sh

This needs Apple's Command Line Tools. Rebuilding does not touch your results.

## Test

    ./test.sh

# CART3R MUSIC Flutter prototype

This is the Flutter-based iPhone version of CART3R MUSIC. It is kept in its own folder and on the `flutter-migration` branch so the existing Swift project remains untouched.

## Current prototype features

- Import audio files using the iPhone Files picker.
- Copy imported tracks into app storage for offline playback.
- Search the local library.
- Favourite and delete tracks.
- Background audio service and Lock Screen playback controls.
- Black and crimson CART3R styling.

The first Flutter build is deliberately a clean baseline. Wi-Fi transfer and playlists can be brought across after this baseline builds reliably.

## Build from Windows

The recommended iOS build route is now Codemagic. The repository root contains `codemagic.yaml`, which creates the iOS project, builds the app without signing, and packages an unsigned IPA for Sideloadly.

1. Sign in to Codemagic using your GitHub account and authorize access to the `CART3R-MUSIC` repository.
2. Add the repository as an app in Codemagic and select the `flutter-migration` branch.
3. Choose the `cart3r-music-ios` workflow from `codemagic.yaml` and start a build.
4. When it succeeds, download the `CART3R-MUSIC-Flutter-unsigned.ipa` artifact and install it with Sideloadly.

No Apple signing certificate is configured in this workflow. The output is intended to be unsigned and then signed during your normal Sideloadly install process.

The original Swift project and its GitHub Actions workflow on `main` have not been changed. GitHub Actions remains available on this branch as a fallback, but its macOS runner allocation has been unreliable.

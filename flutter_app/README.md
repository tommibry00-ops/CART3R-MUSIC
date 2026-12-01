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

Open GitHub Actions, select **Build Flutter iOS IPA**, choose the `flutter-migration` branch, then run the workflow. Download the `CART3R-MUSIC-Flutter-unsigned-IPA` artifact and use Sideloadly to install the IPA.

GitHub must provide a working macOS hosted runner for iOS compilation. Flutter does not remove Apple's Xcode requirement.

# CART3R MUSIC for iPhone

A native SwiftUI offline music player for your iPhone. Import audio files you own, then listen offline with playlists, album art, shuffle, repeat, background audio, and Lock Screen controls. The app does not bundle songs.

## Build the iPhone app from Windows

1. Open this repository's **Actions** tab.
2. Select **Build unsigned iOS IPA**, then choose **Run workflow** on the `main` branch.
3. When the run finishes, download its `CART3R-MUSIC-unsigned-ipa` artifact and extract the ZIP.
4. Open the `.ipa` in Sideloadly and follow its signing steps for your iPhone.

GitHub Actions runs the iOS build on a Mac. The IPA is unsigned; Sideloadly will need to sign it for your device. Installation can require refreshing the app with Sideloadly later.

## App features

- Import your own audio files from the Files app. The app copies them to local iPhone storage for offline playback.
- Create playlists and add tracks to them.
- See embedded album artwork when the audio file contains it.
- Play in the background and use Lock Screen playback controls.
- Shuffle, repeat, seek, and browse your library.

This is the native iOS project. It is not a website. The Xcode project is generated from `project.yml` using XcodeGen during the GitHub Actions build.

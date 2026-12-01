# CART3R MUSIC rebuild

This package contains replacement Swift sources and project.yml for the existing CART3R-MUSIC repository.

## Files
- Replace the three files in `Sources/` with the versions in this package.
- Add `Sources/WiFiTransferServer.swift`.
- Replace root `project.yml`.
- Keep the existing `.github/workflows/build-ipa.yml` workflow (a copy is included).

## Build
Run the existing GitHub Actions workflow named "Build unsigned iOS IPA".

## Wi-Fi transfer
On the iPhone, open the Wi-Fi button in CART3R MUSIC and tap Start transfer.
On a Windows PC on the same Wi-Fi, open the displayed address, enter the six-digit code, select audio files, and upload.

Notes:
- The transfer server runs only while the transfer sheet is open and is stopped when the sheet closes.
- This is a local-network transfer feature, not an internet upload service.
- The first upload may trigger the iOS local network permission prompt.
- AVFoundation format support varies by file type and iOS version. MP3, M4A/AAC and WAV are the safest initial formats; FLAC playback should be tested on the target iOS version.

# CART3R MUSIC Web

A small browser music player for audio files you own. It has a red and black interface, offline library storage, playlists, shuffle, repeat, search, and playback controls. It includes no songs and does not upload your audio.

## Put it in a GitHub repository

1. Download and extract the ZIP.
2. In your GitHub repository, choose **Add file → Upload files**.
3. Upload the contents of this folder to the top level of the repository, including the hidden `.github` folder.
4. Commit to the `main` branch. The included workflow publishes the site with GitHub Pages.
5. In **Settings → Pages**, choose **GitHub Actions** as the build and deployment source if GitHub asks.
6. Open the **Actions** tab and wait for **Publish CART3R MUSIC web app** to finish. GitHub will show the website link in that workflow run and in **Settings → Pages**.

Keep this as a separate repository from CART3R-AI. The app code is in the ZIP; the GitHub Pages website link will be created after you upload it and the workflow publishes successfully.

## Use it

Open the published link, press **Import songs**, and choose audio files. Imported tracks are saved in that browser's local storage on that device. The site shell is cached so it can open offline after its first visit. Use the same browser and device to access the imported library. Browser support for audio formats varies.

For privacy, do not use a shared device or browser profile for personal music files. Clearing the browser's site data will remove the saved library.

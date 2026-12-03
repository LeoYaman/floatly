<p align="center">
  <img src="brand/banner.png" alt="Floatly — YouTube, floating on top" width="100%">
</p>

<p align="center">
  <a href="https://github.com/LeoYaman/floatly/releases/latest/download/Floatly.dmg"><img src="https://img.shields.io/badge/Download-Floatly.dmg-3B5BDB?style=for-the-badge&logo=apple&logoColor=white" alt="Download Floatly.dmg"></a>
  <img src="https://img.shields.io/badge/Safari-macOS-0E1430?style=for-the-badge&logo=safari&logoColor=white" alt="Safari">
</p>

<p align="center">
  <b>Keep YouTube playing in a floating window above every app.</b><br>
  One click (or <kbd>⌥</kbd> <kbd>P</kbd>) and the video pops out of Safari.
</p>

---

## ✨ Features

- **Floating player** — YouTube opens in its own window that stays on top of every app, even when Safari is in the background.
- **Picks up where you are** — playback continues from the same second, and the window follows the Safari tab's queue.
- **Drag anywhere** — move the window by dragging the video; a click still plays and pauses.
- **Search inside the player** — find and play another YouTube video without going back to Safari.
- **Save to playlists** — add the current video to your YouTube playlists using the account you're signed in with in Safari.
- **Related videos** — the *More* button opens a sidebar with suggestions that stays open as you switch videos.
- **Works beyond YouTube** — on other sites Floatly pops the video into macOS Picture-in-Picture.
- **Keyboard shortcut** — <kbd>⌥ Option</kbd> + <kbd>P</kbd>, plus a Floatly button right in YouTube's player controls.

## 📦 Install

**Requirements:** macOS 12 Monterey or later, Safari 15.4 or later. Runs natively on both Apple Silicon and Intel Macs.

1. Download **`Floatly.dmg`** from the [latest release](https://github.com/LeoYaman/floatly/releases/latest).
2. Open it and drag **Floatly** into **Applications**.
3. Open Floatly once. macOS will warn that it can't verify the developer — click **Done**, then go to
   **System Settings → Privacy & Security** and click **Open Anyway**.
4. In Safari, open **Settings → Extensions** and tick **Floatly**.

> [!NOTE]
> Floatly isn't notarized by Apple yet, which is why step 3 is needed. Alternatively, after step 2 run:
> ```bash
> xattr -dr com.apple.quarantine /Applications/Floatly.app
> ```

## 🎬 Usage

1. Open a YouTube video in Safari.
2. Click the Floatly button in the toolbar or in YouTube's player controls — or press <kbd>⌥</kbd> <kbd>P</kbd>.
3. Keep working. Drag, resize, search or save from the floating window.

## 🛠 Build from source

Requires Xcode on macOS.

```bash
git clone https://github.com/LeoYaman/floatly.git
cd floatly
xcodebuild -project Floatly.xcodeproj -scheme Floatly -configuration Release -destination "generic/platform=macOS" build
```

## 📁 Project layout

```
Floatly/               macOS app: floating player window (PlayerWindow.swift)
Floatly Extension/     Safari web extension (content script, background, manifest)
Floatly.xcodeproj      Xcode project
brand/                 Logo, banner and DMG artwork
```

<p align="center"><sub>Made with ☕ by <a href="https://github.com/LeoYaman">LeoYaman</a></sub></p>

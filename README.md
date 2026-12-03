<p align="center">
  <img src="brand/banner.png" alt="Floatly — any web video, floating on top" width="100%">
</p>

<p align="center">
  <a href="https://github.com/LeoYaman/floatly/releases/latest"><img src="https://img.shields.io/github/v/release/LeoYaman/floatly?style=for-the-badge&color=3B5BDB&label=download" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/Safari-macOS-0E1430?style=for-the-badge&logo=safari&logoColor=white" alt="Safari">
  <img src="https://img.shields.io/badge/Chrome-MV3-0E1430?style=for-the-badge&logo=googlechrome&logoColor=white" alt="Chrome">
</p>

<p align="center">
  <b>Pop any video out of the page and keep watching while you work.</b><br>
  One click (or <kbd>⌥</kbd> <kbd>P</kbd>) and the video floats above every window.
</p>

---

## ✨ Features

- **One click** — hit the toolbar button and the video pops out.
- **Keyboard shortcut** — <kbd>⌥ Option</kbd> + <kbd>P</kbd> (<kbd>Alt</kbd> + <kbd>P</kbd> on Windows/Linux).
- **Picks the right video** — the one that's playing, otherwise the biggest one on the page.
- **Toggle** — press again to bring the video back.
- **Private by design** — no tracking, no network requests, and it only touches the tab you click it on.

## 📦 Install

### Safari (macOS)

1. Download **`Floatly.dmg`** from the [latest release](https://github.com/LeoYaman/floatly/releases/latest).
2. Open it and drag **Floatly** into **Applications**.
3. Open Floatly once. macOS will warn that it can't verify the developer — go to
   **System Settings → Privacy & Security** and click **Open Anyway**.
4. In Safari, open **Settings → Extensions** and tick **Floatly**.

> [!NOTE]
> Floatly isn't notarized by Apple yet, which is why step 3 is needed. If the button doesn't show up, you can also run:
> ```bash
> xattr -dr com.apple.quarantine /Applications/Floatly.app
> ```

### Chrome, Edge, Brave, Arc

1. Download the source (`Code → Download ZIP`) and unzip it.
2. Open `chrome://extensions` and turn on **Developer mode**.
3. Click **Load unpacked** and select the folder.

## 🎬 Usage

1. Open a page with a video (YouTube, Twitch, news sites, course platforms…).
2. Click the Floatly button or press <kbd>⌥</kbd> <kbd>P</kbd>.
3. Drag and resize the floating window wherever you like. Press again to close it.

> Videos inside embedded players from another site (iframes) aren't supported yet.

## 🛠 Build from source

```bash
git clone https://github.com/LeoYaman/floatly.git
cd floatly
xcodebuild -project safari/Floatly/Floatly.xcodeproj -scheme Floatly -configuration Release build
```

The web extension itself is plain JavaScript (`manifest.json` + `background.js`), so there's nothing to build for Chrome.

## 📁 Project layout

```
manifest.json     Extension manifest (MV3)
background.js     Picture-in-Picture toggle
icons/            Toolbar and store icons
safari/           Xcode project that wraps the extension for Safari
brand/            Logo, wordmark and banner
```

<p align="center"><sub>Made with ☕ by <a href="https://github.com/LeoYaman">LeoYaman</a></sub></p>

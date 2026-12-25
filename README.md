<div align="center">
  <img src="Resources/AppIcon-preview.png" width="128" alt="Boardshot icon">
  <h1>Boardshot</h1>
  <p><strong>Your recent screenshots, one shortcut away.</strong></p>

  <a href="https://github.com/phukijnat/boardshot/releases/latest/download/Boardshot.dmg"><img src="https://img.shields.io/badge/Download_for_macOS-Boardshot.dmg-0A84FF?style=for-the-badge&logo=apple&logoColor=white" alt="Download Boardshot for macOS" height="44"></a>

  [![Latest version](https://img.shields.io/github/v/release/phukijnat/boardshot?include_prereleases&label=version)](https://github.com/phukijnat/boardshot/releases)
  ![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue)
  [![License: MIT](https://img.shields.io/github/license/phukijnat/boardshot)](LICENSE)

  English · [ภาษาไทย](docs/i18n/README.th.md)
</div>

<p align="center"><img src="docs/demo.gif" width="800" alt="Take three screenshots, press Shift-Command-Space, select all three and drag them into a chat"></p>

Take a screenshot the way you always do, press `⇧⌘Space`, and drag it straight into Slack, Figma, a chat or an issue. No digging through Finder, and no pile of files on your Desktop.

> [!NOTE]
> **Beta.** Boardshot is new and still being tested. Things may break. Please [report bugs or ideas](https://github.com/phukijnat/boardshot/issues/new/choose).

## Features

- **Every shot in one panel.** `⇧⌘Space` opens it: hover to preview, drag into any app, copy, or trash.
- **Your usual shortcuts.** `⌘⇧3`, `⌘⇧4` and `⌘⇧5` work as before, but save to `~/Pictures/Boardshot` instead of the Desktop. You can also capture by tapping the trackpad with four fingers.
- **Files right away.** Boardshot's corner thumbnail doesn't hold the file back like the Mac's does. Click it to open a screenshot in Preview or trim a recording; right-click for Markup and more.
- **Brings in old ones.** Move screenshots your Mac left on the Desktop into Boardshot with one button.
- **Easy to undo.** Quit the app, or turn off one switch, and your Mac's own screenshot settings come back.
- **Private.** No account, no analytics. It only goes online to check for updates.

Works on macOS 14 or later, Apple Silicon and Intel.

## Install

1. [Download **Boardshot.dmg**](https://github.com/phukijnat/boardshot/releases/latest/download/Boardshot.dmg), open it, and drag **Boardshot** into **Applications**.
2. Open Boardshot from Applications. A welcome window walks you through setup and asks before changing anything.

### If macOS says "Boardshot" Not Opened

Boardshot isn't notarized by Apple (that needs a paid developer account), so macOS blocks it the first time. You only do this once; updates from inside the app skip it.

- **macOS 15 or later:** click **Done** (not Move to Trash). Open **System Settings → Privacy & Security**, scroll to the bottom, click **Open Anyway** and confirm. The **Open Anyway** icon in the installer window takes you there.
- **macOS 14:** right-click Boardshot in Applications, choose **Open**, then click **Open** again.

## How to use

| Action | How |
|---|---|
| Open / close the panel | `⇧⌘Space` (change it in Settings) or click the Boardshot icon in the menu bar |
| Take a screenshot from the trackpad | Tap with four fingers (turn it on in Settings) |
| Preview a shot larger | Hover over it (can be turned off in Settings) |
| Select several | `⌘`-click, `⇧`-click, `⌘A`, or drag over empty space |
| Clear the selection | **✕** button in the panel header |
| Use a shot | Drag it into another app; the panel closes by itself |
| Copy | `⌘C`, or the **Copy** button in the panel header |
| Open in Preview | Double-click or `Return` |
| Move to Trash | `⌫`, or trash button → **Delete Selected** (doesn't ask) |
| Delete all | Trash button → **Delete All…** (asks first) |
| Bring in screenshots from the Desktop | **Import N from Desktop** in the panel header, shown when there are any (asks first) |
| Make thumbnails larger or smaller | Magnifier buttons in the panel header |
| Show oldest or newest first | Arrow button in the panel header |
| Move the panel | Drag the header |
| Close | `Esc` or click elsewhere (in settings, `Esc` goes back to your screenshots first) |

The corner thumbnail after a capture:

| Action | How |
|---|---|
| Use it | Drag it into another app |
| Open a screenshot in Preview | Click it |
| Mark up a screenshot | Right-click → **Markup** (**Done** saves over the file) |
| Trim a recording | Click it, drag the yellow handles, then **Trim** |
| More (save a copy, open in another app, show in Finder, delete…) | Right-click |
| Dismiss | Swipe right, or wait 5 seconds |

## Settings

Settings open inside the panel: click the gear button, press `⌘,` while the panel is open, or choose **Settings…** from the menu bar icon. Click the gear again or press `Esc` to go back.

- **Open shortcut**: any combination with `⌘`, `⌃` or `⌥`
- **Four-finger tap**: off (default), or the same as `⌘⇧3`, `⌘⇧4` or `⌘⇧5`. The first two need Screen Recording permission, which macOS may ask for again after an update
- **Keep screenshots in Boardshot**: on or off
- **Thumbnail after capture**: Boardshot's, the Mac's own (the file arrives once the thumbnail goes away, and it may not appear on a second display), or none
- Larger preview on hover, open at login, menu bar icon, automatic update checks
- **Show Welcome Again**: the first-launch window

## What Boardshot changes on your Mac

Boardshot asks first. If you say yes, it changes the same things you'd find under **Options** in `⇧⌘5`: screenshots are saved as files in `~/Pictures/Boardshot`, and the floating thumbnail is replaced by Boardshot's own (unless you keep the Mac's).

Your own settings are remembered and put back whenever you quit Boardshot or turn off **Keep screenshots in Boardshot**. Nothing else on your Mac is touched.

<details>
<summary>Exactly which settings</summary>

Boardshot writes these keys in `com.apple.screencapture`:

| Key | Set to | Why |
|---|---|---|
| `location`, `location-screenshot`, `location-screenrecording` | `~/Pictures/Boardshot` | The save folder. macOS 27 is expected to read the last two. |
| `target`, `target-screenshot`, `target-screenrecording` | `file` | Captures sent to the clipboard or Preview never become a file Boardshot can see. |
| `show-thumbnail` | off, or on if you pick the Mac's thumbnail | The floating thumbnail. |

Nothing is restarted, so screenshots keep working while this happens. If Boardshot quits or crashes, the originals go back, so while it's closed your Mac saves screenshots the way it did before.

</details>

## FAQ

**Does it move the screenshots already on my Desktop?**
Only if you ask. When your old screenshot folder (usually the Desktop) holds screenshots or screen recordings, the welcome window offers to import them, and the panel shows **Import N from Desktop**. Importing moves them into `~/Pictures/Boardshot`. Only files your Mac made by capturing the screen are moved; everything else stays where it is.

**I already save screenshots to a custom folder. What happens to that setting?**
Boardshot remembers it and puts it back when you turn off **Keep screenshots in Boardshot**.

**Does Boardshot send anything over the internet?**
Only the update check, which reads [`appcast.xml`](appcast.xml) from this repo. You can turn automatic checks off in Settings.

**Why isn't it notarized?**
Notarization needs a paid Apple developer account. The app is open source and you can [build it yourself](#feedback--contributing) (see **Build from source**).

## Uninstall

1. Quit Boardshot. This puts your screenshot settings back.
2. Move `/Applications/Boardshot.app` to the Trash.

Your screenshots stay in `~/Pictures/Boardshot`.

Deleted the app while it was running? Paste this into Terminal to go back to the Mac's default screenshot settings:

```bash
for k in location location-screenshot location-screenrecording target target-screenshot target-screenrecording show-thumbnail; do defaults delete com.apple.screencapture $k; done
```

## Feedback & contributing

Found a bug or have an idea? [Open an issue](https://github.com/phukijnat/boardshot/issues/new/choose). Pull requests are welcome too.

<details>
<summary>Build from source</summary>

Needs Xcode Command Line Tools (`xcode-select --install`). Xcode itself is optional.

```bash
git clone https://github.com/phukijnat/boardshot.git
cd boardshot
./tools/build.sh
open build/Boardshot.app
```

`build.sh` downloads Sparkle (the update framework) into `vendor/` on first run and builds a universal app into `build/`. Use `./tools/build.sh --install` to replace the copy in Applications instead.

Your own builds are signed ad hoc, so macOS may ask again for permissions, such as access to the Desktop when importing, after each rebuild.

[CONTRIBUTING.md](CONTRIBUTING.md) covers the code layout and how releases are made.

</details>

If Boardshot makes sharing screenshots feel instant, a ⭐ on the repo helps other people find it.

## Acknowledgements

- [Sparkle](https://sparkle-project.org) for in-app updates.

## License

Boardshot is free and open source under the [MIT License](LICENSE). © 2026 phukijnat

You're welcome to fork, change and share the code under that license. If you publish your own build, including on the Mac App Store, please give it a different name and icon so people can tell it apart. The name Boardshot and its icon are for the official app, which is only released from [this repo's Releases page](https://github.com/phukijnat/boardshot/releases).

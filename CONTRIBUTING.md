# Contributing

Bug reports, ideas and pull requests are welcome. Please open an issue first for larger changes, so we can agree on the approach.

## Build

```bash
./tools/build.sh            # build into build/
./tools/build.sh --install  # also install to /Applications and relaunch
./tools/build.sh --dmg      # also make dist/Boardshot-<version>.dmg
```

No Xcode project: `build.sh` calls `swiftc` directly and downloads the pinned Sparkle release into `vendor/` on first run. The app's name, bundle ID, version and update feed are in `tools/config.sh`.

Note: running the app changes your screenshot location (see the README). Untick **Keep screenshots in Boardshot** in Settings to restore it.

## Code layout

| File | What it does |
|---|---|
| `Sources/main.swift` | App delegate, menu bar menu |
| `Sources/Panel.swift` | The screenshot panel |
| `Sources/ShotStore.swift` | Watches the screenshot folder |
| `Sources/Onboarding.swift` | First-launch window (asks before changing settings, thumbnail choice, try a screenshot) |
| `Sources/ExitGuard.swift` | Puts the macOS thumbnail back if Boardshot crashes or is force quit |
| `Sources/CornerThumb.swift` | Corner thumbnail after a capture |
| `Sources/FourFingerTap.swift` | Recognizes a four-finger tap (check it with `tools/check_tap.swift`) |
| `Sources/TapTrigger.swift` | Reads the trackpad (private MultitouchSupport framework) and starts the capture |
| `Sources/ScreencaptureSettings.swift` | Reads/writes `com.apple.screencapture` and restores originals |
| `Sources/BoardChrome.swift` | The board's glass surface, toolbar buttons and the gear's reveal |
| `Sources/SettingsPage.swift` | Settings, shown on the board behind the gear |
| `Sources/Prefs.swift` | Preferences and the `tr("English")` helper |
| `Sources/Updater.swift`, `UpdateWindow.swift` | Sparkle updates, and the window that shows them |

## Languages

All UI text goes through `tr("English text")`. The English text is the key; translations are in `Resources/<code>.lproj/Localizable.strings`. `LANGUAGES` in `tools/config.sh` says which ones go into the app: only English for now. The Thai translation is kept in the repo.

To add or update a language:

1. Copy `Resources/th.lproj` to `Resources/<code>.lproj` and translate the right-hand side. Keep `%@` and `%lld`; if the order changes, number them (`%2$@`).
2. `./tools/check_translations.sh` lists missing and unused lines. Run it after changing any UI text too.
3. Try it: `LANGUAGES="en <code>" ./tools/build.sh`. With more than one language, Settings and the welcome window show a language picker.
4. To release it, add the code to `LANGUAGES` in `tools/config.sh`.

## App icon

`Resources/AppIcon.svg` is the artwork and `Resources/AppIcon-preview.png` its 1024 px export. After changing them, run `./tools/make_icon.sh` to rebuild `AppIcon.icns`. The menu bar icon is drawn in `Sources/MenuBarIcon.swift`.

## First-launch window

To check how a step looks without resetting your settings, run the built binary with a preview state. It changes no setting and prints the window number for `screencapture -l`:

```bash
BOARDSHOT_ONBOARDING_PREVIEW=thumbnail build/Boardshot.app/Contents/MacOS/Boardshot
```

States: `welcome`, `confirm`, `thumbnail`, `try`, `try-done`, `done`, `done-declined`, `done-approval`, `whats-new`. Add `BOARDSHOT_PREVIEW_DARK=1` for dark mode, or `BOARDSHOT_PREVIEW_LANG=<code>` for another language in the build. To go through it for real, use **Settings → Show Welcome Again**.

## README demo GIF

`docs/demo.gif` is generated, not recorded. If you change how the panel looks, rebuild it and commit the new GIF:

```bash
./tools/demo/make_demo.sh
```

Needs macOS 26 or later, a Retina display, **Reduce Transparency** off and ffmpeg (`brew install ffmpeg`). The panel in the clip is the real one from `Panel.swift`, opened in a window outside the screen so that macOS draws its glass, then captured (no Screen Recording permission needed); the desktop, windows and cursor around it come from `tools/demo/main.swift`, the sample screenshots from `tools/demo/samples.swift`. The photos in `tools/demo/assets/` are AI-generated. Still frames for checking land in `build/demo/`.

## Making a release (maintainers)

Needs the update-signing key in your Keychain (account `boardshot`, made with `vendor/Sparkle/bin/generate_keys --account boardshot`). **Back it up**: `vendor/Sparkle/bin/generate_keys --account boardshot -x boardshot-key.txt`, store the file somewhere safe and offline, then delete it. If the key is lost, existing users can no longer receive updates.

1. Add a `## x.y.z` section to `CHANGELOG.md` and commit.
2. `./tools/release.sh x.y.z` — sets the version, builds the dmg, signs it and adds it to `appcast.xml`.
3. Create the GitHub release `vx.y.z` and attach both `dist/Boardshot-x.y.z.dmg` and `dist/Boardshot.dmg` (the README download button points at `Boardshot.dmg` in the latest release) **before** pushing `appcast.xml`, so the update link works when the app sees it.
4. Commit, tag and push (the script prints the commands).

To try an update end to end without publishing: `./tools/release.sh x.y.z --local`, then serve `build/local-feed` on port 8000. Builds made this way point at `http://localhost:8000`, so reinstall a normal build afterwards.

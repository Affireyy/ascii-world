# Agent guide: Ascii World

macOS menu bar app that draws live ASCII wallpapers. Swift with AppKit, Core Text and ServiceManagement. No Xcode project, package manifest or third-party dependencies.

## Files

| File | Purpose |
|---|---|
| `main.swift` | All app code |
| `build.sh` | Compiles, builds the icon and app bundle, signs it and creates the DMG |
| `icon.png` | 1024 x 1024 source for the app icon |
| `readme.md` | User documentation |

## Build

Run `bash build.sh` on macOS with Apple's Command Line Tools. It targets macOS 13 on `arm64` and `x86_64`. AppKit is not available on Linux, so the app cannot be compiled there.

There are no automated tests. Do not report a change as working unless it has been built and tried on a Mac.

## Layout of `main.swift`

- `Theme`, `Wallpaper`, `BloomColor`: menu options. Their raw values are used as menu titles and saved settings.
- `palette`: every character color. Cells store an index into it.
- `Canvas`: base character grid with `put`, `text`, `clear`, `plant` and `step`.
- `Garden`, `Bloom`, `BlackHole`, `PetalDrift`: one `Canvas` subclass per wallpaper.
- `WallpaperView`: draws the background, then batches glyphs by color.
- `AppDelegate`: one window per screen, animation timer, menu, saved settings and login item.

## Adding a wallpaper

1. Subclass `Canvas`. Override `step(_:theme:)`, and `plant()` for restart behavior.
2. Add a case to `Wallpaper` and to `makeScene`.
3. Check the background logic in `WallpaperView.draw`. Every wallpaper except Garden currently gets solid black.
4. Update `readme.md`.

## Rules

- Grid characters must be ASCII. `put` drops anything else, and a space means an empty cell. To erase a cell, write 32 to `chars` directly.
- Append new colors to the end of `palette` so existing indices stay valid.
- `Canvas.inks` starts as a copy of `palette`. `Bloom` appends ten slots to it and blends them for color fades.
- `Bloom.time` resets every cycle. Use `Bloom.clock` for anything that must stay continuous.
- Cells are taller than they are wide. Use `aspect` (cell height / width) when drawing round shapes.
- Keep the menu bar area (`topInset`) a flat color with no characters.
- Renaming an enum raw value breaks users' saved choice. Menu handlers also match items by these titles, so avoid duplicate titles within a menu.
- Changing the bundle ID (`local.asciiworld`) resets saved settings and affects the login item.
- Keep per-frame work light. The timer runs at 12 fps and skips hidden windows.
- Do not commit build output such as `.dmg` or `.app` files.
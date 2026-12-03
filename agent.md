# Agent guide: Ascii World

Ascii World is a macOS menu bar app that draws live ASCII wallpapers on every display, behind the desktop icons. It is written in Swift with AppKit, Core Text, QuartzCore, ServiceManagement and CryptoKit. It has no Xcode project, package manifest or third-party dependencies.

Repository: https://github.com/affireyy/ascii-world (public, default branch `main`)

## Before you change anything

- Read this file, then the code you are changing. If they disagree, the code is right: fix this file too.
- AppKit is not available on Linux, so the app can only be compiled and run on macOS.
- A syntax check or code review is not a successful build. Say exactly what you did and did not verify.
- Do not publish a release, push, or change repo settings unless the owner asks. A release reaches installed apps automatically.

## Files

| File | Purpose |
|---|---|
| `main.swift` | Wallpapers, rendering, menu and app lifecycle. Holds the only top-level code. |
| `control-panel.swift` | Optional native wallpaper gallery and settings window |
| `updater.swift` | `Updater`: checks, verifies and installs GitHub releases |
| `VERSION` | The one place the version number is set, for example `1.2.0` |
| `build.sh` | Compiles, makes the icon and app bundle, signs it and creates the DMG |
| `release.sh` | Builds and publishes a GitHub release |
| `tests/` | Focused macOS checks for coverage detection, playback and menu settings |
| `previews/` | Default-setting GIF recordings for the README |
| `icon.png` | 1024 x 1024 source for the app icon |
| `readme.md` | User documentation |
| `agent.md` | This guide |
| `.gitignore` | Excludes `.DS_Store`, `*.dmg`, `*.app/` and the local `test-os/` experiment |

## Build and run

Needs macOS with Apple's Command Line Tools (`xcode-select --install`).

```bash
bash build.sh              # build the DMG and open it
NO_OPEN=1 bash build.sh    # build without opening it
bash tests/test-coverage.sh # run coverage, playback and menu checks on macOS
bash tests/test-updater.sh  # check release selection and beta version ordering
```

`build.sh` compiles `main.swift` and `updater.swift` for `arm64` and `x86_64` with a macOS 13 target, joins them with `lipo`, builds the icon with `sips` and `iconutil`, writes `Info.plist`, signs ad hoc and creates `Ascii World.dmg`.

The default build also compiles `control-panel.swift` with `CONTROL_PANEL`. `GUI=0 bash build.sh` omits the optional panel and restores all wallpapers in the menu; the small integration hooks in `main.swift` are conditionally compiled.

**Add every new Swift file to the `swiftc` line in `build.sh`.** Only `main.swift` may contain top-level statements.

The `Info.plist` heredoc expands shell variables, so avoid a literal `$` in it.

Bundle facts: ID `local.asciiworld`, executable `AsciiWorld`, `LSUIElement` is true (no Dock icon), minimum macOS 13.0.

## Architecture

```
AppDelegate
 |- one borderless NSWindow per screen (desktop window level, ignores the mouse)
 |    \- WallpaperView
 |         |- BackdropView   CAGradientLayer, changes only with the sky
 |         |- GlyphView      transparent, draws the characters
 |         \- Canvas         the simulation: Garden, Bloom, BlackHole, PetalDrift, Rainstorm, JapaneseLandscape, StarrySky, Planet or Saturn
 |- Timer at 12 fps (exists only while a display can animate)
 |- Optional 1 s coverage timer
 |- NSStatusItem menu
 \- Updater
```

### One frame

1. `AppDelegate.tick` skips covered displays and windows whose `occlusionState` is not visible.
2. `WallpaperView.tick(dt)` calls `canvas.step(dt)`.
3. `updateBackdrop` changes the gradient only if the shown sky changed.
4. `GlyphView.draw` groups non-empty cells by color and makes one `CTFontDrawGlyphs` call per color.

Windows are rebuilt when screen parameters change. Scenes restart when that happens. Wallpaper windows use sRGB to match the palette and avoid larger HDR backing surfaces while retaining full display resolution.
Black-background wallpapers support System, Light and Dark appearance. `WallpaperView` follows the app's effective system appearance and refreshes even while paused; `GlyphView` caches contrast-adjusted light inks without changing the scene palette. Garden and Japanese Landscape retain their own skies.

### Canvas

A grid of `cols` x `rows` cells, at least 20 x 15. `chars[i]` is an ASCII byte (32 means empty), `colors[i]` is an index into `inks`, and `i = row * cols + col`. Row 0 is the top.

| Method | Purpose |
|---|---|
| `put(x, y, char, color)` | Draws one cell. Ignores spaces, non-ASCII and off-grid positions. |
| `text(x, y, string, color)` | Copies ASCII bytes into a row. Spaces leave cells untouched. |
| `clear()` | Empties the grid |
| `step(dt)` | Advances the scene by `dt` seconds and redraws the grid |
| `apply(option:animated:)` | Applies a title from the wallpaper's options menu |
| `plant()` | Behind **Restart Animation** |

Drawing order matters: later calls overwrite earlier ones. To erase a cell, write 32 to `chars` directly.

## Wallpapers

### Garden
- `WeatherFX` adds overcast, wind, rain, snow, settled snow and lightning to Garden and Japanese Landscape. Weather is off by default; preview modes work without networking.
- Opt-in live weather uses Open-Meteo, with a saved city or an IP-based approximate location from ipwho.is (ipapi.co fallback). Fetching runs only while a weather wallpaper is animating; in-flight requests may finish after pausing.
- `step` draws back to front: sky, meteor, birds, hills, flowers, grass, rabbit, petals with butterflies or fireflies, bees, then shed petals.
- `Flower.growth` below 0 means not sprouted. It passes through stem, bud and open head. After `life` seconds fully grown, `wilt` sheds petals and reseeds it.
- `wind(x)` is a gentle breeze plus a gust that sweeps across every 14 seconds.
- `Theme.auto` follows the clock: day 08-17, dusk 06-08 and 17-21, otherwise night. Draw code receives the resolved `mode`.
- Birds, bees and butterflies are hidden at night. Fireflies appear only at night. Stars and meteors are hidden by day.

### Bloom
- Four petal rings (`layers`) and a center of seeds on a spiral. The cycle is 48 s, closing over the last 7 s down to a small bud that never disappears.
- `time` resets each cycle. `clock` never resets. Use `clock` for anything that must stay continuous, such as rotation.
- Colors live in ten extra `inks` slots (tip and base per ring, two for the center). They start fading 4 s before the cycle ends, over 8 s. A menu pick fades over 1.5 s, or applies at once when paused.
- `distances` and `angles` are computed once. `box(radius)` limits loops to cells a circle can reach.

### Black Hole
- `prepareCells` stores everything that does not move for each lit cell. `drawHole` only animates the swirl.
- The shadow is one column wider on each side, on purpose, so it does not look tall.
- Seven color slots in `inks`, coolest to hottest, filled from `HoleColor.heat`.
- Background stars are pushed outward near the hole. `matter` spirals inward.
- If you change geometry constants, make the change in both `prepareCells` and `drawMatter`.

### Petal Drift
- Three depth layers, drawn far to near. Near petals are larger and faster.
- `wind` changes direction smoothly, with a 20 s main period.
- Each petal keeps a random `shade`, so changing the color set recolors it in place.

### Rainstorm
- Individually colored ASCII rain shares a slowly shifting downwind drift and varied fall speeds.
- Bright branching lightning strikes appear more often and grow over multiple frames. Thunder is represented visually; the wallpaper does not play audio.
- `StormColor` provides the rain and bolt colors.

### Japanese Landscape
- A lantern-lit tiered building and two sakura trees sit among hills, garden details and a stone path; petals, clouds, lights and fireflies animate.
- `Theme` controls the sky independently of Garden, including the clock-following default.
- `plant()` prepares static landscape characters and building occlusion; animation uses the cached scene and keeps moving details off building cells. Smaller grids omit some foreground details.

### Starry Sky
- Twinkling stars and shooting stars animate over a cached Milky Way; occasional meteor showers share a direction.
- `StarColor` selects the star and meteor palette, and `plant()` restarts the animation.

### Planets
- `Planet` draws Mercury, Venus, Earth, Mars, Jupiter, Uranus and Neptune from a `PlanetBody`; `PlanetLook` re-colors it. `Saturn` is a separate scene with `SaturnColor` palettes.

## Menu and saved settings

Settings are in `UserDefaults`.

| Key | Type | Meaning |
|---|---|---|
| `wallpaper` | String | `Wallpaper` raw value |
| `theme` | String | Garden sky |
| `bloomColor` | String | Bloom color set |
| `blackHoleColor` | String | Black Hole color set |
| `petalColor` | String | Petal color set |
| `stormColor` | String | Rainstorm color set |
| `landscapeSky` | String | Japanese Landscape sky |
| `starColor` | String | Starry Sky color set |
| `weatherMode` | String | Weather mode; off by default |
| `wallpaperAppearance` | String | System, Light or Dark; defaults to Dark |
| `weatherCityName`, `weatherCityLat`, `weatherCityLon` | String, numbers | Selected city for live weather |
| `saturnColor` | String | Saturn palette |
| `mercuryLook`, `venusLook`, `earthLook`, `marsLook`, `jupiterLook`, `uranusLook`, `neptuneLook` | String | Planet look |
| `hiddenMenuWallpapers` | String array | Wallpapers hidden from the menu when the optional panel is included |
| `pauseInLowPower` | Bool | Off by default |
| `pauseWhenCovered` | Bool | Off by default; pauses each display covered by one fullscreen or maximized window |
| `autoUpdate` | Bool | On when not set |
| `includePrereleases` | Bool | Off by default; opt in to beta releases as well as stable releases |
| `resumePaused` | Bool | One-time flag that keeps a manual pause across an update restart |

Enum raw values are both menu titles and saved values. Renaming one resets that choice for users. The single **Wallpaper Options** submenu is rebuilt from the selected `Wallpaper.options`. The wallpaper handler matches items by title.
For Garden and Japanese Landscape, it also contains a shared **Weather** submenu. The browser exposes its mode and location actions separately from the sky picker.

When prereleases are enabled, the menu displays process CPU and physical memory footprint. CPU samples use one-core percentages and are refreshed only while the menu is open.

The optional panel dispatches the existing menu actions rather than maintaining separate wallpaper or settings state. Its live previews use the display's desktop dimensions and saved options, and pause when the window is not active. The browser maintains that display's aspect ratio while resizing.

**Start at Login** uses `SMAppService.mainApp`. Its state is re-read each time the menu opens.

## Pausing

`isPaused` is a manual pause or (`pauseInLowPower` and macOS Low Power Mode). Call `updatePlayback()` after changing either or `pauseWhenCovered`. It manages the timers and updates the menu. It also runs on `NSProcessInfoPowerStateDidChange`.

When `pauseWhenCovered` is enabled and playback is otherwise active, a one-second timer checks on-screen normal-layer windows against each display's usable area. Only a single near-opaque window covering the area counts. Covered displays stop stepping; when all are covered, the 12 fps timer stops until a display becomes uncovered. This is a geometry heuristic, not a guarantee of opaque content or combined-window coverage.

A paused view must still show a full picture. When a scene is built or restarted while paused, `warmUp` runs 28 steps of 0.5 s. Every `step` must cope with `dt` of 0 and 0.5.

## Updates and releases

### Flow in `Updater`

1. Runs 15 s after launch and every 6 hours if `autoUpdate` is on, when that setting is turned on, or from the menu.
2. Reads `releases/latest` from GitHub by default. When prereleases are enabled, reads every page of the public releases list and selects the newest compatible non-draft stable or beta release.
3. Compares numeric dotted versions and `-beta.N` tags (optional leading `v`); a final version sorts after its betas. Only newer versions install. An installed beta is not downgraded when the option is turned off.
4. Checks that the app is not on a disk image or translocated and that its folder is writable.
5. Downloads the asset named exactly `AsciiWorld.dmg` and requires its SHA-256 to match the asset's `digest`.
6. Mounts it read-only, copies `Ascii World.app` to a staging folder, runs `codesign --verify`, and checks the bundle ID, numeric bundle version and full release version.
7. Swaps the app with `replaceItemAt`, starts a shell that reopens it after exit, and quits.

Automatic runs install without asking and fail silently (logged with `NSLog`). A version that failed is not retried automatically until the app restarts. Menu checks ask before installing and show errors.

### Contract: do not break these

Installed copies rely on all of the following. Changing one can strand them on an old version.

- Repo owner and name, and the repo being public
- Asset name `AsciiWorld.dmg`
- App name inside the DMG: `Ascii World.app`
- Bundle ID `local.asciiworld`
- Stable releases have numeric dotted tags that match `VERSION` exactly (a leading `v` is tolerated); the numeric bundle version matches the stable tag.
- Prerelease tags use `1.2.3-beta.1` format; `AsciiWorldReleaseVersion` stores the full version while `CFBundleShortVersionString` stays numeric. Older apps cannot discover betas; install an app with the opt-in manually or release it to the stable channel first.

### Publishing

For stable releases, raise `VERSION`, commit and push `main`, then run `bash release.sh`. For test releases, work on `prerelease`, use `1.2.3-beta.1` in `VERSION`, commit and push, then run `bash release.sh --prerelease`. Increment the beta number for each test. Merge tested changes into `main` and use the matching final numeric version when ready. Both modes require a clean tree matching the remote and a tag that does not already exist. Beta releases are marked prerelease and never latest.

### Security

- The checksum and the download both come from GitHub. They catch corruption, not a compromised account or repo.
- `codesign --verify` on an ad hoc signature checks integrity, not who built the app.
- Never put a GitHub token in the app or repo. Keep all update URLs HTTPS.
- Developer ID signing with a signer check would be the next hardening step.

## Adding a wallpaper

1. Subclass `Canvas`. Override `step(_:)`, `apply(option:animated:)` and `plant()`.
2. Add an options enum with `String` raw values. The first case is the default.
3. Add a case to `Wallpaper` and cover `makeScene`, `options` and `defaultsKey`.
4. Check `WallpaperView.updateBackdrop`. Garden and Japanese Landscape use a sky gradient; the other wallpapers use solid black.
5. Update `readme.md` and this file.

## Rules

- Grid art must be ASCII.
- Append new colors to the end of `palette` so existing indices stay valid. `colors` is `UInt8`, so `inks` can hold at most 256.
- Cells are taller than wide. Multiply row distances by `aspect` (cell height / width) for round shapes.
- Keep the menu bar strip (`topInset`) flat, with no characters.
- Keep per-frame work light. Compute anything that depends only on grid size in `init`. Reuse buffers.
- Do UI work and change `Updater` state on the main thread. Downloading and installing run in the background.
- Match the existing style: small types, short comments that explain why.
- Do not commit build output.

## Manual test checklist

- [ ] `bash build.sh` finishes without errors
- [ ] All seven wallpapers animate, and the Garden and Japanese Landscape gradients show behind the text
- [ ] Wallpaper Options changes with the selected wallpaper, and choices survive a relaunch
- [ ] Browser previews animate while the window is active, arrows only browse, Apply changes the wallpaper, and settings and menu visibility stay synchronized
- [ ] Pause and Resume work, and switching wallpaper while paused shows a full scene
- [ ] Low Power Mode pauses and resumes the app when the toggle is on
- [ ] With Pause When Covered on, fullscreen and maximized windows pause their display and uncovering resumes it; other displays keep animating
- [ ] Pause When Covered survives relaunch and works with manual pause and Low Power Mode
- [ ] Multiple displays, and connecting or removing one, work
- [ ] Start at Login works from Applications, including after an update
- [ ] An older installed version updates to a newer release and relaunches
- [ ] **Check for Updates...** reports up to date on the newest version
- [ ] CPU use in Activity Monitor is reasonable for each wallpaper

## Troubleshooting

| Symptom | Check |
|---|---|
| No published release found | A release exists and is not a draft or prerelease, and the repo is public |
| Release has no `AsciiWorld.dmg` | It was made by hand. Use `release.sh`. |
| Wrong identifier or version | The tag does not match the `VERSION` used for the build |
| Cannot write to the folder | The app is in a folder this account cannot change |
| GitHub status 403 or 429 | Likely the unauthenticated rate limit. Wait and retry. |
| See background errors | Search Console for `Ascii World update` |
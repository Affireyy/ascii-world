# Ascii World

Live, colorful ASCII wallpapers for macOS, written in Swift.

## Wallpapers

These previews are 10-second recordings with the default options, not live previews; their loops may not be seamless. Garden and Japanese Landscape default to a sky that follows the time of day.

### Garden

Growing, wilting and regrowing flowers, hills, clouds, wind gusts and a hopping rabbit. Bees, birds and butterflies appear by day and dusk, shooting stars at dusk and night, and fireflies at night.

![Animated Garden wallpaper](previews/garden.gif)

### Bloom

A large flower that opens, turns and closes on a black background.

![Animated Bloom wallpaper](previews/bloom.gif)

### Black Hole

A swirling disk, light bending around the dark center, infalling gas and twinkling stars.

![Animated Black Hole wallpaper](previews/black-hole.gif)

### Petal Drift

Near and far petals tumbling on a wind that swings from side to side.

![Animated Petal Drift wallpaper](previews/petal-drift.gif)

### Rainstorm

Rain streams diagonally under a shifting wind, with brighter, more frequent branching lightning that grows across the black sky.

![Animated Rainstorm wallpaper](previews/rainstorm.gif)

### Japanese Landscape

Tiered pagodas and sakura trees stand beneath a mountain, with drifting petals, clouds and a sky that follows the time of day.

![Animated Japanese Landscape wallpaper](previews/japanese-landscape.gif)

## Requirements

- macOS 13 or later
- Apple's Command Line Tools: `xcode-select --install`

## Build and install

```bash
bash build.sh
```

This compiles a universal app (Apple silicon and Intel), creates `Ascii World.dmg` and opens it. Drag **Ascii World** onto **Applications**, then open it from there.

The app is ad-hoc signed and not notarized. If you share the DMG with another Mac, macOS will likely block it at first.

## Usage

Ascii World has no Dock icon. Use **✿** in the menu bar.

| Menu item | What it does |
|---|---|
| Garden / Bloom / Black Hole / Petal Drift / Rainstorm / Japanese Landscape | Switches wallpaper |
| Wallpaper Options | Shows settings for the selected wallpaper: Garden or landscape sky, Bloom colors, Black Hole colors, Petal colors or Storm colors |
| Pause / Resume | Stops or continues the animation |
| Restart Animation | Restarts the current wallpaper's animation |
| Pause in Low Power Mode | Pauses automatically while macOS Low Power Mode is on. Off by default. |
| Pause When Covered | Pauses each display when a single fullscreen or maximized window covers its usable area. Off by default. |
| Update Automatically | Installs new releases and restarts the app. On by default. |
| Check for Updates... | Checks now and asks before installing |
| Version | Shows the installed version |
| Start at Login | Opens the app when you log in. Install it in Applications first. |
| Quit Ascii World | Closes the app and reveals your normal wallpaper |

Your wallpaper, each wallpaper's option and the pause settings are saved.

## Updates

Ascii World gets updates from this repo's [latest GitHub release](https://github.com/affireyy/ascii-world/releases). With **Update Automatically** on, it checks about 15 seconds after launch and then every 6 hours. It installs a newer version and restarts without asking. Background errors are silent. Use **Check for Updates...** to see them.

Pushing a commit does not update installed apps. Only a published release does.

Automatic updating needs the app to be somewhere your account can write to, such as Applications, and not running from the disk image. The repo must stay public. Versions older than 1.2.0 have no updater, so install 1.2.0 by hand.

The download is checked against the SHA-256 that GitHub reports. The app is not signed with a Developer ID, so this does not protect you if someone gains control of the GitHub account or repo.

### Publishing a release

1. Raise the number in `VERSION`.
2. Commit and push.
3. Run `bash release.sh` (needs GitHub CLI, signed in).

## How it works

The app draws a borderless window on each display, behind the desktop icons. Clicks pass through it. It does not change your macOS wallpaper setting or the lock screen.

The animation runs at 12 fps and skips redrawing windows that macOS reports as hidden. With **Pause When Covered** enabled, the app checks once a second for an opaque window covering a display's usable area and pauses that display until it is uncovered. This is a geometry-based estimate; overlapping smaller windows and translucent content may not be detected accurately. The animation timer stops when all displays are covered or the app is paused. The background is a separate layer that changes only with the sky, and Bloom and Black Hole precompute their fixed geometry.

## Troubleshooting

- **Strip or blur behind the menu bar:** macOS draws the menu bar. The app keeps the area behind it free of characters. You can also check your menu bar background and Reduce transparency settings.
- **High CPU or battery use:** lower `fps` in `main.swift` and rebuild. This also affects animation smoothness.
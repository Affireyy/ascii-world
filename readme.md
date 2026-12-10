# Ascii World

Live, colorful ASCII wallpapers for macOS, written in Swift.

## Wallpapers

These previews are recordings, not live previews; their loops may not be seamless. Garden, Japanese Landscape and Christmas default to a sky that follows the time of day.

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

A lantern-lit, tiered building is framed by two sakura trees and a garden, with drifting petals, clouds, fireflies and a sky that follows the time of day.

![Animated Japanese Landscape wallpaper](previews/japanese-landscape.gif)

### Starry Sky

A twinkling starfield with a distant Milky Way, shooting stars and occasional meteor showers. Choose Classic, Ice Blue, Golden, Aurora, Rose or Confetti in **Wallpaper Options**.

![Animated Starry Sky wallpaper](previews/starry-sky.gif)

### Planets

Mercury, Venus, Earth, Mars, Jupiter, Saturn (with rings), Uranus and Neptune each have a slowly spinning shaded globe. Choose Natural, Vivid or Monochrome in **Wallpaper Options** (Saturn has its own palettes).

#### Mercury

![Animated Mercury wallpaper](previews/mercury.gif)

#### Venus

![Animated Venus wallpaper](previews/venus.gif)

#### Earth

![Animated Earth wallpaper](previews/earth.gif)

#### Mars

![Animated Mars wallpaper](previews/mars.gif)

#### Jupiter

![Animated Jupiter wallpaper](previews/jupiter.gif)

#### Saturn

![Animated Saturn wallpaper](previews/saturn.gif)

#### Uranus

![Animated Uranus wallpaper](previews/uranus.gif)

#### Neptune

![Animated Neptune wallpaper](previews/neptune.gif)

### Christmas

A snowy village where two elves build a snowman on a loop beside a big Christmas tree. Strings of lights hang from poles and the cottage eaves, windows glow, the chimney smokes, and fireworks go off over the hills while the snow keeps falling. The sky follows the time of day. Choose the tree's light color (Multicolor, Warm White, Cool White, Red, Green, Blue, Gold or Rainbow Chase) in **Wallpaper Options > Tree Lights**. The snow is drawn on its own layer, separate from the scenery.

![Animated Christmas wallpaper](previews/christmas.gif)

### The Canopy

An empty swing hangs from a branch under willow leaves beside a lake. Shafts of sunlight slant down through gaps in the foliage, the willow fronds sway, the water sparkles and a few leaves drift down. A soft gradient from green through blue to near-black sits behind the text. Choose the light (Morning, Midday, Golden Hour or Evening) in **Wallpaper Options**.

![Animated The Canopy wallpaper](previews/the-canopy.gif)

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

Choose **Open Ascii World...** for the optional wallpaper browser. Use the arrows
to browse, then **Apply** to change your wallpaper. The settings icon opens the
settings panel. Previews are separate live scenes using your saved wallpaper
settings and the display's desktop dimensions; details won't exactly match the
running desktop. The browser keeps that display's aspect ratio when resized.
Use the close button in the upper-right corner to close the browser.
In Settings, choose which wallpapers appear in the menu
bar; all remain available in the browser, even if none are shown in the menu.

| Menu item | What it does |
|---|---|
| Garden / Bloom / Black Hole / Petal Drift / Rainstorm / Japanese Landscape / Starry Sky / Mercury / Venus / Earth / Mars / Jupiter / Saturn / Uranus / Neptune / Christmas / The Canopy | Switches wallpaper |
| Wallpaper Options | Shows settings for the selected wallpaper, including weather for Garden and Japanese Landscape and tree lights for Christmas |
| Appearance | Chooses System, Light or Dark for wallpapers with black backgrounds |
| Pause / Resume | Stops or continues the animation |
| Restart Animation | Restarts the current wallpaper's animation |
| Pause in Low Power Mode | Pauses automatically while macOS Low Power Mode is on. Off by default. |
| Pause When Covered | Pauses each display when a single fullscreen or maximized window covers its usable area. Off by default. |
| Update Automatically | Installs new releases and restarts the app. On by default. |
| Include Prerelease Updates | Opts in to test releases as well as stable releases and shows CPU and memory usage in the menu. Off by default. |
| Check for Updates... | Checks now and asks before installing |
| Version | Shows the installed version |
| Start at Login | Opens the app when you log in. Install it in Applications first. |
| Quit Ascii World | Closes the app and reveals your normal wallpaper |

Your wallpaper, each wallpaper's option and the pause settings are saved.

Appearance defaults to Dark to preserve the original look. Choose **System** to
follow macOS appearance, or **Light** for a light background and adjusted colors.
Light colors are brighter and more saturated while keeping contrast against the background.
Garden, Japanese Landscape, Christmas and The Canopy keep their own sky or backdrop settings.

Weather is off by default and shared by Garden and Japanese Landscape. With
either selected, use **Wallpaper Options > Weather** (or the browser settings)
to choose a rain, thunderstorm or snow preview, or opt in to live weather.
Live weather uses an approximate location
from your IP address (via ipwho.is, with ipapi.co as a fallback), or a city you
choose with **Set City...**. The selected location is sent to Open-Meteo for
weather data; city searches also use Open-Meteo. Weather is refreshed roughly
every 15 minutes while a weather wallpaper is animating. **Use My Location**
clears the saved city and enables live weather.

To build without the gallery and restore all wallpapers to the menu bar, run
`GUI=0 bash build.sh`. This omits the separate control panel;
the existing menu and wallpaper settings still work.

## Updates

Ascii World gets updates from this repo's [latest GitHub release](https://github.com/affireyy/ascii-world/releases). With **Update Automatically** on, it checks about 15 seconds after launch and then every 6 hours. It installs a newer version and restarts without asking. Background errors are silent. Use **Check for Updates...** to see them.

With **Include Prerelease Updates** on, checks also consider published beta releases and install the newest compatible version. The automatic-update setting applies to both channels. Prereleases may be less reliable. Turning the option off does not downgrade an installed beta; it stays installed until a newer stable release is available. The option cannot be changed while an update is in progress.

With prereleases enabled, the menu shows the app's CPU usage and physical memory footprint. CPU is averaged over one second while the menu is open; 100% means one fully used CPU core, so it can exceed 100%.

The prerelease option is available in stable versions 1.4.2 and later. Older versions must update to a newer stable release before opting in.

Pushing a commit does not update installed apps. Only a published release does.

Automatic updating needs the app to be somewhere your account can write to, such as Applications, and not running from the disk image. The repo must stay public. Versions older than 1.2.0 have no updater, so install 1.2.0 by hand.

The download is checked against the SHA-256 that GitHub reports. The app is not signed with a Developer ID, so this does not protect you if someone gains control of the GitHub account or repo.

### Publishing a release

1. Raise the number in `VERSION`.
2. Commit and push.
3. Run `bash release.sh` (needs GitHub CLI, signed in).

### Testing a prerelease

Work on the `prerelease` branch. Set `VERSION` to a new version such as `1.4.2-beta.1`, commit and push that branch, then run `bash release.sh --prerelease`. Increase the beta number for each test release. Opted-in users receive it without changing GitHub's latest stable release.

When ready, bring the tested changes into `main`, set `VERSION` to the corresponding final version (for example `1.4.2`), and publish normally. The final version sorts after its betas.

## How it works

The app draws a borderless window on each display, behind the desktop icons. Clicks pass through it. It does not change your macOS wallpaper setting or the lock screen. Wallpaper windows use sRGB to reduce graphics memory use while retaining full display resolution.

The animation runs at 12 fps and skips redrawing windows that macOS reports as hidden. With **Pause When Covered** enabled, the app checks once a second for an opaque window covering a display's usable area and pauses that display until it is uncovered. This is a geometry-based estimate; overlapping smaller windows and translucent content may not be detected accurately. The animation timer stops when all displays are covered or the app is paused. The background is a separate layer that changes only with the sky, and Bloom and Black Hole precompute their fixed geometry.

## Troubleshooting

- **Strip or blur behind the menu bar:** macOS draws the menu bar. The app keeps the area behind it free of characters. You can also check your menu bar background and Reduce transparency settings.
- **High CPU or battery use:** lower `fps` in `main.swift` and rebuild. This also affects animation smoothness.

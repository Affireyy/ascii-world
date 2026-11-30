# Ascii World

Live, colorful ASCII wallpapers for macOS, written in Swift.

## Wallpapers

| Wallpaper | What you see |
|---|---|
| **Garden** | Growing, wilting and regrowing flowers, hills, clouds, wind gusts and a hopping rabbit. Bees, birds and butterflies appear by day and dusk, shooting stars at dusk and night, and fireflies at night. |
| **Bloom** | A large flower that opens, turns and closes on a black background. |
| **Black Hole** | A swirling disk, light bending around the dark center, infalling gas and twinkling stars. |
| **Petal Drift** | Near and far petals tumbling on a wind that swings from side to side. |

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
| Garden / Bloom / Black Hole / Petal Drift | Switches wallpaper |
| Bloom Colors | Picks a color set, or cycles through all of them (Bloom only) |
| Pause / Resume | Stops or continues the animation |
| Restart Animation | Replants the garden, restarts Bloom with the next color in the cycle, reshuffles the Black Hole's stars and gas, or scatters new petals |
| Auto / Day / Dusk / Night | Sets the sky (Garden only) |
| Start at Login | Opens the app when you log in. Install it in Applications first. |
| Quit Ascii World | Closes the app and reveals your normal wallpaper |

Your wallpaper, Bloom color and sky choices are saved.

## How it works

The app draws a borderless window on each display, behind the desktop icons. Clicks pass through it. It does not change your macOS wallpaper setting or the lock screen.

The animation runs at 12 fps and skips redrawing windows that macOS reports as hidden.

## Troubleshooting

- **Strip or blur behind the menu bar:** macOS draws the menu bar. The app keeps the area behind it free of characters. You can also check your menu bar background and Reduce transparency settings.
- **High CPU or battery use:** lower `fps` in `main.swift` and rebuild. This also affects animation smoothness.
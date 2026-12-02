# LightBulb for macOS

A native macOS menu bar take on [LightBulb](https://github.com/Tyrrrz/LightBulb) (Windows):
warms the screen's color temperature after sunset and returns it to normal in the morning.

## Features
- Day / night color temperature (2500–6600 K / 1900–6600 K) and brightness
- Sunrise & sunset set manually, or calculated from your location (lat/lon or one-click "Use my location")
- Smooth transition with adjustable duration (0–180 min) and offset
- Live preview while dragging sliders
- Disable temporarily: 15 min / 1 h / 3 h / until tomorrow morning
- Optional pause while a full-screen app is in front (videos, games)
- Global shortcut **⌃⌥⌘B** to toggle
- Launch at login
- Works on all connected displays; keeps their ColorSync calibration; restores colors on quit

## Build & install
Requires Xcode command-line tools, macOS 15+.

```bash
./build.sh            # -> build/LightBulb.app
./build.sh install    # copies to /Applications (or ~/Applications) and launches it
```

## Notes
- Turn off macOS **Night Shift** (System Settings › Displays › Night Shift) — it stacks with LightBulb.
- Uses `CGSetDisplayTransferByTable` (gamma tables), the same mechanism f.lux-style tools use.

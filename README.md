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

## Download & install (no coding needed)
Requires macOS 15 (Sequoia) or newer. Works on Apple Silicon and Intel Macs.

1. Download **[LightBulb.zip](https://github.com/SchastliviyXD/LightBulb-mac/releases/latest/download/LightBulb.zip)** (latest release).
2. Double-click the zip to unzip it, then drag **LightBulb.app** into your **Applications** folder.
3. Open LightBulb. macOS will say it *"could not verify"* the app (it isn't signed with a paid Apple Developer ID). Click **Done**.
4. Open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway** next to LightBulb. Confirm with your password or Touch ID.
5. A 💡 icon appears in the menu bar. Click it to turn LightBulb on and off, or click **Settings…** to set your sunrise and sunset (or use your location).

You only need to do step 4 once.

**Tips**
- Turn off macOS **Night Shift** (System Settings → Displays → Night Shift). If both are on, the effects add up.
- Turn on **Launch at login** in LightBulb's Settings so it starts automatically.
- To uninstall: quit LightBulb from its menu, then move it from Applications to the Trash.

## Build from source
Requires Xcode command-line tools (`xcode-select --install`), macOS 15+.

```bash
./build.sh            # -> build/LightBulb.app
./build.sh install    # copies to /Applications (or ~/Applications) and launches it
```

## Notes
- Turn off macOS **Night Shift** (System Settings › Displays › Night Shift) — it stacks with LightBulb.
- Uses `CGSetDisplayTransferByTable` (gamma tables), the same mechanism f.lux-style tools use.

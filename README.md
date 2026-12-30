# CirroPane for macOS

**CirroPane for macOS** (`v1.0.0`) is a standalone native SwiftUI (`arm64` Apple silicon) macOS application that updates your Mac's Desktop wallpapers across all connected displays using **18 static, zero-animation weather-matched wallpapers**, with an optional **Firefox Native Messaging Sync Bridge**.

## Features
- **Zero-Animation Static Desktop Wallpapers:** 18 crisp, zero-EXIF atmospheric wallpapers (9 conditions × Day/Night) applied across all connected displays with 1-click **Restore Previous Wallpaper**.
- **Open-Meteo Live Weather Sync & Opt-In CoreLocation GPS:** Manual city search or opt-in coarse (`0.01°` ~ 1.1 km) macOS CoreLocation GPS with pause/lock-aware polling (`15 / 30 / 60 min`).
- **Accessible Monochrome UI & Full macOS Standards:** `#000000`/`#FFFFFF` high-contrast UI (`>= 16 pt`, `✓ ` active ticks), synchronized `Settings` (`Light`/`Dark`/`Auto` modes, `Launch App at Login`, unassigned-by-default `Shortcut Mapping`, first-open dimensions matching main window, top-right `gearshape.fill` toggle), persistent multi-monitor window frame restoration, "Invisible Window" Dock reopen, and standardized `Help` menu with MIT-style Boolean `Search Help`.
- **Optional Firefox Sync Bridge:** Embedded `arm64` `CirroPaneBridge` Native Messaging helper with 1-click enable/disable in Settings.

## Build Locally
```bash
python3 scripts/generate_macos_assets.py
./scripts/build_app.sh
```

## Attribution, Documentation & Privacy
- Weather data by [Open-Meteo.com](https://open-meteo.com/), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
- Homepage: `https://www.crispvanelabs.com/cirropane`
- Privacy Policy: `https://www.crispvanelabs.com/cirropane/privacy`
- Support: `https://www.crispvanelabs.com/cirropane/support`

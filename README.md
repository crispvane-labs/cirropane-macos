# CirroPane for macOS

**CirroPane for macOS** is a standalone native SwiftUI (`arm64` Apple silicon) macOS application that updates your Mac's Desktop wallpapers across all connected displays using **18 static, zero-animation weather-matched wallpapers**, with an optional Firefox Native Messaging sync bridge.

## Features (One-Feature-at-a-Time Build)
- **Feature Slice 1:** Zero-PII SwiftUI `arm64` macOS app, monochrome zero-EXIF `.icns` app icon, 18 static zero-EXIF atmospheric wallpapers, accessible `#000000`/`#FFFFFF` monochrome UI (`>= 16 pt`, `✓ ` active ticks, `Light`/`Dark`/`Auto` modes), persistent multi-monitor window frame restoration, and 1-click **Restore Previous Wallpaper**.
- **Upcoming Slices:** Open-Meteo manual city sync, opt-in macOS CoreLocation GPS (`0.01°` rounding), full `Settings` window (`Launch App at Login`, unassigned `Shortcut Mapping`), standardized `Help` menu with Boolean `Search Help`, and optional Firefox Native Messaging bridge.

## Build Locally
```bash
python3 scripts/generate_macos_assets.py
./scripts/build_app.sh
```

## Documentation & Privacy
- Homepage: `https://www.crispvanelabs.com/cirropane`
- Privacy Policy: `https://www.crispvanelabs.com/cirropane/privacy`
- Support: `https://www.crispvanelabs.com/cirropane/support`

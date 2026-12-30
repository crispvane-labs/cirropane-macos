# Privacy Policy — CirroPane for macOS

**Effective Date:** 30 December 2026  
**Public Policy URL:** `https://www.crispvanelabs.com/cirropane/privacy`

- **Zero Accounts & Zero Telemetry:** CirroPane for macOS requires no account, collects no analytics, and tracks zero user activity.
- **Local-First Persistence:** Preferences, custom shortcuts, saved locations, and multi-monitor window positions are stored locally in `UserDefaults`.
- **Optional Coarse Location (`0.01°` ~ 1.1 km):** Both Manual City search and opt-in macOS CoreLocation GPS round coordinates to `0.01°` before querying Open-Meteo over HTTPS with ephemeral zero-cookie sessions. CirroPane has no servers of its own; Open-Meteo receives standard HTTPS metadata including IP address under `https://open-meteo.com/en/terms`.
- **Optional Firefox Sync Bridge:** Writes only a local zero-PII JSON preset snapshot (`firefox-bridge-state.json`) and optional Native Messaging host manifest when explicitly enabled; removed in one click when disabled.
- **Support:** `https://www.crispvanelabs.com/cirropane/support`

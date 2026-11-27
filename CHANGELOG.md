# Shark Nexus for HyperOS — Changelog

## `v2.2-nexus` (`versionCode: 24`)

### Visual Identity & Navigation
- **Chained `SHARK NEXUS` Splash Screen:** Preserves the primary 60 FPS hyperspace tunnel intro (`splash_animation.mp4`, trimmed cleanly before legacy Chinese frames) and cross-fades straight into the matte-obsidian **`SHARK NEXUS`** static splash before entering the Lobby.
- **Cybernetic Shark Nexus Mascot:** Updated the top-left **System Info** lobby icon and the **GameDock** game-start launch banner (`Shark Nexus — Enabled`, `Reject Call`, `Shield Notice`, `Clear Memory`) with widened, clip-free badges.
- **Navbar `Shark Stream` Shortcut:** Added 1-tap **Shark Stream** directly to the left of **Home** in the bottom navigation bar, with real-time red dot (`● LIVE`) status indicator when streaming.

### Shortcut Settings, Streaming & Root Daemon (`shark_rootd.sh v2.0.4`)
- **Updated `Setting Center → Shortcut Settings`:** Removed 3 dead JoyUI slots (`Game Accelerate`, `Voice Optimize`, `Bluetooth Stereo`), upgraded **Clear Memory** to the 6-blade vortex icon, fixed clipped native labels (`Anti-Mistouch`, `Landscape Lock`, `Portrait Lock`), and added 6 live **Shark Nexus** circular shortcut cards (`iPad 4:3`, `Hunt Mode`, `Bypass Charge`, `Live RTMP`, `PC Stream`, `Scripts`).
- **Real-Time `● LIVE` Sync:** `BlackSharkStream` reports live RTMP state to `shark_rootd.sh v2.0.4` (with automatic watchdog cleanup), illuminating the green `#00D766` disc on `Live RTMP` in `Shortcut Settings` and the navbar unread dot.
- **Dynamic Version Sync & Leaner Package (`-8 MB`):** `System Info` and `BlackSharkStream` read `module_ver` dynamically from `module.prop`, and dead demo videos were stripped from `BlackSharkGameLauncher.apk` (`65 MB → 57 MB`).
- **Native Root Manager OTA (`updateJson`):** Added Magisk / KernelSU / SukiSU Ultra 1-tap OTA update support via GitHub Releases.

---

## `v2.1-nexus` (`versionCode: 23`)
- Official rebrand to **Shark Nexus** while keeping module ID `sharkspace_hyperos_port` for seamless upgrades.
- **GameDock HUD `v29`** with treated Black Shark `#FFFFFF` vector icons (`iPad 4:3`, `Live RTMP`, `PC Stream`, `Scripts`, `Hunt Mode`, `CleanRAM`) and zero-redundancy 6-tab **GameConfig** (`Performance`, `Display`, `Touch`, `Audio`, `Network`, `Nexus`).
- **BlackSharkStream Add-on (`64 KB`, Pure Java, `0 .so`):** Zero-copy H.264/AAC RTMP/RTMPS live streaming with internal game audio + integrated Wireless ADB (`:5555`) PC Stream hub.
- **Dynamic Multi-Ratio Downscaler & iPad View 4:3**, **HyperOS Edge-Gesture Lock**, and **Custom Root Script Slots (1–4)** in `Setting Center → Pro Tools`.

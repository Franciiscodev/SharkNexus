# Shark Nexus for HyperOS — Changelog

## `v2.5-nexus` (`versionCode: 28`)

### Shark Nexus Graphics Engine (`v0.8`)
- **Depth-Aware 3D FX (Vulkan):** Added 4 real-time Z-buffer shaders powered by Lapis Depth capture — **`Depth AO`** (ambient occlusion), **`Depth Fog`**, **`Auto-Focus Bokeh DoF`**, and **`Depth Outlines`** — each with live intensity and contextual parameter sliders, combinable freely with 3D LUTs, presets, and Stage B filters.
- **MSAA Depth Support & Adreno Optimization:** Added `2× / 4× MSAA` depth sampling (`sampler2DMS`) plus mid-frame depth snapshot support and half-resolution depth export (4× less GPU bandwidth on Adreno 650/735), unlocking **`LAPIS DEPTH ✓`** in games like GRID Autosport.
- **Snapdragon SGSR 2 Temporal:** Added temporal anti-aliased upscaling (`Off | SGSR 1 | SGSR 2`) using Luwes / hardware motion vectors, 5-tap Fast Lanczos reconstruction, and `3×3` variance clamping.
- **Unified Splitscreen & Retro CRT Refinement:** `Splitscreen Before / After` now covers Stage B screen-space effects (`Old Film`, `Retro CRT`, `Halftone`, `Vignette`, `Film Grain`) in addition to Stage A, Depth FX, and SGSR 2, with a crisp `1 px` `#00D766` green divider line. `Retro CRT` pixel scaling was refined for clean readability at all intensities.
- **Daemon & UI (`shark_rootd.sh v2.3.0`, `GameDock v31`):** Added allowlisted `AFME_DEPTH_FX` control, `lapis=depth` live telemetry (`LAPIS DEPTH ✓`), boot failsafes, and updated `System Info` to `v2.5-nexus` / `Graphics Engine v0.8`.

---

## `v2.4-nexus` (`versionCode: 27`)

### Shark Nexus Graphics Engine (`v0.7-beta`)
- **Lapis HUD-Clean Vulkan:** Integrated real-time Vulkan scene classification (`liblapis_rs.a`) to separate the 3D scene from the HUD — applying Frame Generation and Stage A filters cleanly to the 3D world while keeping UI/minimap/text crisp with zero ghosting (`LAPIS HUD-CLEAN ✓`).
- **Luwes Optical Flow & True Interpolation on Vulkan:** Ported the 4-level optical-flow engine to Vulkan alongside OpenGL ES, supporting both low-latency Extrapolation and smooth bidirectional True Interpolation.
- **3D LUT Color Grading (`.cube`) + 6 Kelir Stylised Shaders:** Added 4 built-in `17³` 3D LUTs (`Teal / Orange`, `Cyberpunk`, `Warm Film`, `Tactical`), custom `.cube` file loading from `/sdcard/SharkNexus/LUTs/`, and 6 stylised shaders (`Tilt-Shift`, `Painterly`, `Watercolor`, `Old Film`, `Retro CRT`, `Halftone`).
- **Crash-Safety Sentinel & Anti-Flicker Sync:** Added per-feature crash guards that auto-bypass failing features on next launch, plus Vulkan↔GLES semaphore pool synchronization fixing menu flicker with combined filters + Splitscreen.

---

## `v2.3.1-nexus` (`versionCode: 26`)
- **Dedicated `Frame Gen` HUD Tile (`GameDock v30`):** Added a custom Black Shark vector tile in the in-game HUD with 1-tap toggle, live FPS label, and a long-press **Shark Nexus Graphics** quick modal.
- **Cleaner `Display` Tab:** Removed legacy duplicate `Color Enhancement` card in favor of the GPU Live Filters stack.
- **`144 Hz` & Live Stats Fixes (`shark_rootd.sh v2.1.1`):** Improved display refresh detection on HyperOS 4 / Android 17 tablets (`144 Hz` on `muyu`) and reliable `AFME-STATS` telemetry polling.

---

## `v2.3-nexus` (`versionCode: 25`)
- **Initial Shark Nexus Graphics Engine (`v0.6`):** Introduced per-game opt-in Vulkan OEM + OpenGL ES Zygisk Frame Generation (`2×–4×`), **Snapdragon SGSR 1**, **Anisotropic Filtering (`2×–16×`)**, **Texture LOD Bias**, **3D Adaptive VRS**, **11-Stage GPU Live Filters** (`Vivid`, `HDR Gaming`, `Night Vision`, `Cinema`, `Colorblind`, `Custom`, `Splitscreen`), GPU clock floor, and anti-cheat reminder banners.

---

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

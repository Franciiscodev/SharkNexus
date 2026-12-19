# Shark Nexus — Changelog

## `v3.0-nexus` (`versionCode: 33`)
- **Universal HyperOS + AOSP Support (Android 14–17):** Full compatibility across both **Xiaomi HyperOS 1–4** and **pure AOSP custom ROMs** (LineageOS, crDroid, Evolution X, Project Infinity X, PixelOS, etc.) via an embedded parent-first ART shim (`miui_aosp_shim`) across all MIUI-dependent APKs (including Shark Chan) with zero framework contamination.
- **Dual-Flavor Root Daemon (`MIUI` / `AOSP`):** Auto-detects ROM flavor at boot and adapts Display/Refresh Rate (`min/peak_refresh_rate`), Color Enhancement & Hunt Mode (`SurfaceFlinger 1015`), CleanRAM (dynamic active launcher whitelist + `mksh` metric fix), Touch/Edge-Guard, and boot permissions cleanly without MIUI-only API calls on AOSP.
- **AOSP Corner-Swipe Preemption (`GameDock`):** Added outer-band diagonal preemption in `SharkCornerGestureMonitor` plus immediate session pre-warm so natural top-corner swipes reliably open GameDock without being intercepted by AOSP's `edge-swipe` Back gesture or blocking game corner buttons.
- **AOSP Stability & UI Polish:**
  - Protected `HideIconUtil` against missing `com.miui.home.app.hide` provider (prevents post-reboot crash loops on AOSP).
  - Replaced white-on-white `targetSdk 29` AOSP Toasts with crisp dark **Black Shark IR4S** styled pills across GameLauncher, GameDock, Discovery, and GameSupport.
  - Updated **System Info** & **Shark Time** labels to detect AOSP vs. HyperOS accurately, compacted telemetry lines against landscape clipping, and fixed AFME OpenGL ES readiness reporting to verify an active/enabled Zygisk runtime (`VK ONLY` when Zygisk is absent).
- **Shark Time Auto-Start Fix:** Restored automatic `RecordService` startup on game entry when `Manual Recording` is enabled so the floating SharkBall and clip recording work out of the box on both HyperOS and AOSP.

---

## `v2.8-nexus` (`versionCode: 32`)
- **Smart Auto Mode on Adreno 7xx:** Prevents AFME `Auto` from calling crash-prone `glExtrapolateTex2DQCOM` on Adreno 7xx GPUs (routing cleanly to `Motion` with `Luwes` fallback in both Vulkan & OpenGL ES layers).
- **Next-Gen Telemetry HUD (`GodEye`) + Performance Compass Boost:**
  - Upgraded floating monitor (`SharkMonitorOverlayView`) with 10+ live metrics (`FPS`, `Gen FPS`, `CPU%`, `GPU%`, `GPU Clock`, `RAM%`, `SoC/Battery Temp`, `CPU Clock`, `Network Ping`, `Power Draw`), 4 selectable styles (`Pill`, `Bar`, `Rings` circular % gauges, `Graph` dual real/gen FPS sparkline), light translucent original-style tint (`Original / Soft / Dark`), scale presets, independent bitmask metric toggles, and 500 ms adaptive `shark_telemd` sampling.
  - Replaced legacy broken drag-and-drop Monitor list in Setting Center (`Monitor Floating Window`) with the clean IR4S HUD customization & displayed-metrics grid, plus `PerformanceMaster` Compass `1s` polling, fixed cluster frequency readout, and `GPU · AFME · SoC Temp` strip.
- **Shark Time Video & Audio Boost:** Fixed Android 14+ PackageParser installation (`foregroundServiceType="0xa0"`) + auto-granted media/overlay permissions on boot, and added independent controls for **Resolution** (`480p / 720p / 1080p / Native`), **Frame Rate** (`30 / 60 / 90 / 120 FPS` with expanded 16k-entry rewind buffer), **Bitrate Quality** (`6M / 12M / 18M / 26M`), **Video Codec** (`H.264 / H.265`), and **Sound Source** (`Mute / Game / Mic / Game + Mic` via HyperOS PCM16 software mixer), synced across Setting Center, SharkBall dialog, and GameDock tile long-press.
- **Russian (`Русский`) Localization:** Added full dynamic Russian (`ru`) language support across all custom Shark Nexus UIs (Lobby, Setting Center, GameDock, HUD tiles/Monitor, Shark Time, Scout Mode, and Shark Stream) alongside updated `values-ru` and `values-ru-rRU` APK string resources.
- **Bypass Charging for Xiaomi HyperOS 3+ MCA (`SM8735` / POCO F7 `onyx`):** Added `mca_voter` bypass mode using `mca_charge_interface` (`charge_enable` / `input_suspend` pausing `quick` Charge Pump + `ichg_limit` capping `buck` at `1` mA with `50` mA fallback) for true `0` mA battery bypass on stock Xiaomi MCA kernels, plus clean boot failsafe recovery.

---

## `v2.7-nexus` (`versionCode: 31`)
- **Trilingual Support (`EN` / `PT-BR` / `简体中文`):** All custom Shark Nexus features across Lobby, GameDock, HUD tiles, Scout Mode, and Shark Stream now follow your system language automatically.
- **Privacy-Hardened Permissions:** Removed unnecessary Contacts, Call Log, Phone, Location, and Microphone requests across the suite — zero intrusive permission popups on first launch.
- **Cleaner UI & Release Editions:** Cleaned up remaining internal labels/subtitles across menus, simplified module metadata, and added a **Lite** download option (without Shark Chan, ~139 MB) alongside the **Full** package (~222 MB).
- **Background Telemetry Upgrade:** Replaced shell-based telemetry polling with a lightweight native service for smoother monitoring and lower overhead.

---

## `v2.6-nexus` (`versionCode: 30`)
- **Non-Adreno Compatibility & 144 Hz Fix:** Auto-detects Adreno GPUs during install (preserving native Color Enhancement on MediaTek/Pixel/Exynos) and fixes 144 Hz frame pacing on tablets like Xiaomi Pad 7 Pro.
- **Zero-Blocking Corner Swipe:** GameDock top-corner swipe no longer blocks touch buttons inside games.
- **UI & Utility Upgrades:** Black Shark switches in the Graphics drawer, bidirectional Eco/Performance sync, upgraded CleanRAM, new **About** section with GitHub/Telegram links, and live GitHub OTA update checking.

---

## `v2.5-nexus` (`versionCode: 28–29`)
- **Shark Nexus Rebrand & MOBA-Style Graphics Drawer:** Full rebrand to **Shark Nexus** with custom splash screen and a non-dimming floating Graphics drawer from the `Frame Gen` HUD tile.
- **Vulkan Depth 3D FX & SGSR 2:** Added Depth AO, Depth Fog, Auto-Focus Bokeh DoF, Depth Outlines, Snapdragon SGSR 2 Temporal upscaling, and unified Splitscreen Before/After.

---

## `v2.4-nexus` (`versionCode: 27`)
- **HUD-Clean Vulkan & Optical Flow:** Separates the 3D scene from the HUD so menus and minimaps stay crisp during Frame Generation and Live Filters, plus Vulkan optical flow and true interpolation.
- **3D LUTs & Stylised Filters:** Added built-in + custom `.cube` 3D LUTs, 6 stylised filters (`Retro CRT`, `Old Film`, `Watercolor`, etc.), and automatic crash-safety guards.

---

## `v2.3-nexus` (`versionCode: 25–26`)
- **Shark Nexus Graphics Engine Launch:** Introduced per-game opt-in Vulkan & OpenGL ES Frame Generation (`2×–4×`), SGSR 1, Anisotropic Filtering, Texture LOD Bias, Adaptive VRS, Live Shader Filters, and the dedicated `Frame Gen` HUD tile.

---

## `v2.2-nexus` (`versionCode: 24`)
- **Visual Identity & Shortcuts:** Custom Shark Nexus splash, refreshed Lobby/GameDock branding, navbar **Shark Stream** shortcut with live red dot, updated **Shortcut Settings**, and native root-manager OTA updates.

---

## `v2.1-nexus` & Earlier
- Initial HyperOS 1–4 (Android 14–17, 64-bit-only & 16 KB ready) port of the Black Shark gaming suite with GameDock, Bypass Charging, iPad 4:3 View, Hunt Mode, Scout Mode, Shark Stream (RTMP + Wireless PC Stream), Custom Scripts, and optional add-ons.

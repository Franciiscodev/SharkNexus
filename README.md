<p align="center">
  <img src="image/shark_nexus.png" alt="Shark Nexus for HyperOS" width="100%" />
</p>

<h1 align="center">Shark Nexus for HyperOS</h1>

<p align="center">
  <a href="module_build/module.prop"><img src="https://img.shields.io/badge/version-v2.2--nexus-00D766?style=for-the-badge" alt="Version" /></a>
  <a href="#compatibility"><img src="https://img.shields.io/badge/HyperOS-1%20%7C%202%20%7C%203%20%7C%204-2979FF?style=for-the-badge" alt="HyperOS" /></a>
  <a href="#compatibility"><img src="https://img.shields.io/badge/Android-14%20%E2%80%93%2017%20(SDK%2034--37)-3DDC84?style=for-the-badge" alt="Android" /></a>
  <a href="#compatibility"><img src="https://img.shields.io/badge/ARM64--v8a-64--bit--Only%20%26%2016%20KB%20ELF-FF6D00?style=for-the-badge" alt="Arch" /></a>
  <a href="#installation"><img src="https://img.shields.io/badge/Magisk%20%7C%20KernelSU%20%7C%20SukiSU%20Ultra-black?style=for-the-badge" alt="Root" /></a>
</p>

**Shark Nexus** is a complete, modular **Magisk / KernelSU / SukiSU Ultra** gaming suite bringing the authentic Black Shark JoyUI experience and dedicated HyperOS hardware bridges to **Xiaomi / POCO / Redmi phones and tablets running HyperOS 1–4 (Android 14–17)**.

Designed with **zero HyperOS framework contamination**: it isolates only `hydra.jar` and never modifies `miui*.jar`, `SecurityCenter`, `Settings`, or `services.jar`. All hardware tuning runs securely through the allowlisted `shark_rootd.sh` (`v2.0.4`) background daemon — apps never invoke `su`.

---

## What's New in Shark Nexus `v2.2`

- **Refreshed Shark Nexus Visual Identity (Mascot, Navbar & 2nd Splash):**
  - **Home `System Info` Mascot:** Top-left lobby badge updated to the high-resolution cybernetic **Shark Nexus** mascot.
  - **Bottom Navbar `Shark Stream` Shortcut:** Added the dedicated **`Shark Stream`** quick-launch icon directly to the left of the **Home** icon in the bottom navigation bar for 1-tap access to Live RTMP & PC Stream without leaving your Lobby position.
  - **Custom `SHARK NEXUS` Second Splash Screen:** Preserves the iconic primary tunnel intro video (`splash_animation.mp4`) and seamlessly cross-fades straight into the full-bleed matte-obsidian **`SHARK NEXUS`** static splash before entering the Lobby (also shown cleanly when Opening Animation is disabled).
- **Updated `Setting Center → Shortcut Settings` (`QuickSettingFragment`):**
  - Removed 3 non-functional JoyUI slots (`Game Accelerate`, `Voice Optimize`, `Bluetooth Stereo`) and added **6 live Shark Nexus shortcut cards** (**`iPad 4:3`**, **`Hunt Mode`**, **`Bypass Charge`**, **`Live RTMP`**, **`PC Stream`**, **`Scripts`**) using native Black Shark circular icon discs plus the upgraded 6-blade vortex **`Clear Memory`** icon.
- **Redesigned `GameDock` Game-Start Launch Banner:**
  - Replaced the legacy launch shark with the resized cybernetic **Shark Nexus** mascot and updated the 4-row status banner to **`Shark Nexus` (`Enabled`)**, **`Reject Call`**, **`Shield Notice`**, and **`Clear Memory`** with wider, clip-free typography.
- **Live RTMP / RTMPS Broadcast & PC Stream Hub (`BlackSharkStream.apk`, ~64 KB Pure Java, `0 .so`):**
  - Hardware zero-copy **H.264 + 48 kHz Stereo AAC-LC** streaming (`720p30 / 720p60 / 1080p60`, `2.5–8.0 Mbps CBR`) directly to **YouTube Live, Twitch, Kick, and OBS / LAN** with privileged **Internal Game Audio** capture (`AudioPlaybackCapture` + `CAPTURE_AUDIO_OUTPUT`) and zero `MediaProjection` pop-ups.
  - Draggable in-game floating **`● LIVE · FPS · Mbps · [ ■ STOP ]`** status pill over any game.
  - Integrated **One-Tap PC Stream / Wireless ADB (`:5555`)** directly on the **`PC Stream & Diag`** tab with auto-close security policies (`Screen Off / 5 min / Manual`), automatic close on Wi-Fi drop or reboot, and 1-tap `scrcpy --tcpip=<IP>:5555 --max-fps=120` copy.
- **Dynamic Multi-Ratio Downscaler & iPad View 4:3 (`GameConfig → Display` & HUD `iPad 4:3`):**
  - Per-game **AOSP GameManager Downscale** (`Native / 85% / 75% / 65% / 55%`) that lowers game render resolution with zero HUD/overlay distortion.
  - **Global WM Scale**, **iPad View 4:3** (`1080×1440` ultra-wide vertical FOV), and **Hybrid 4:3 + Downscale** (`808×1080`) with automatic tablet ratio detection and multi-layer failsafe reset on game exit, screen off, and boot.
- **HyperOS Edge-Gesture Lock (`GameConfig → Touch` & HUD `AntiMistouch`):**
  - Activates HyperOS native double-swipe gesture protection (`gb_boosting`) combined with invisible `16dp×200dp` lower-edge exclusion strips and Touch HAL mode 7 — blocking accidental edge swipes **without** forcing the 3-button navigation bar (`Full Shield | Double-Swipe | Touch HAL`).
- **Root Shell Script Slots (`Setting Center → Pro Tools` & HUD `Scripts`):**
  - 4 user-configurable root script slots (`/data/adb/shark_scripts/slot_1..4.sh`, strict `root:root 0700` validation, 10s timeout) with 1-tap sample template creation, optional **Per-Game Auto Hooks** (`on_start/<pkg>.sh` and `on_stop/<pkg>.sh`), and an instant in-game **Quick Root Scripts** overlay modal from the HUD.
- **GameDock HUD `v29` with Treated Black Shark Vector Icons:**
  - Added 4 new quick tiles to the expandable HUD rail: **`iPad 4:3`**, **`Live RTMP`**, **`PC Stream`**, and **`Scripts`**, plus refreshed Black Shark vector icons for **`Hunt Mode`** and **`CleanRAM`**, while removing non-functional JoyUI CN plugins.
- **Zero-Redundancy Reorganized Layout (`GameConfig` + `Setting Center` + Fullscreen `System Info`):**
  - Every feature now lives in one clear home: all visual controls unified under **`GameConfig → Display`**, gesture protection under **`GameConfig → Touch`**, power & dock system under the renamed **`GameConfig → Nexus`** tab, launcher scripts & emergency display reset under **`Setting Center → Pro Tools`**, and all streaming/ADB controls inside **`BlackSharkStream`**.
- **Native 1-Tap OTA Updates (`updateJson`):**
  - Integrated Magisk / KernelSU / SukiSU Ultra OTA support directly in `module.prop` via `update.json` so future releases can be updated in 1 tap from your root manager.

---

## Screenshots

<details>
<summary><strong>Click to expand real device showcase (HyperOS 4 · Android 17)</strong></summary>
<br />

| Shark Nexus Home Lobby | GameDock HUD `v29` (In-Game) |
| :---: | :---: |
| <img src="image/screenshots/01_home_lobby.jpg" alt="Shark Nexus Home Lobby" width="100%" /> | <img src="image/screenshots/02_hud_v29.jpg" alt="GameDock HUD v29" width="100%" /> |
| **System Info Dashboard (`v2.2-nexus`)** | **Setting Center → Shortcut Settings** |
| <img src="image/screenshots/03_system_info.jpg" alt="System Info Dashboard" width="100%" /> | <img src="image/screenshots/04_shortcut_settings.jpg" alt="Shortcut Settings" width="100%" /> |
| **Shark Stream (Live RTMP & PC Stream)** | **GameDock Game-Start Launch Banner** |
| <img src="image/screenshots/05_shark_stream.jpg" alt="Shark Stream Hub" width="100%" /> | <img src="image/screenshots/06_gamedock_banner.jpg" alt="GameDock Launch Banner" width="100%" /> |

</details>

---

## Complete Feature Overview

### Core Suite *(Always Installed)*
| Component | Package | Description |
| :--- | :--- | :--- |
| **Shark Nexus Lobby** | `com.blackshark.gamelauncher` | Clean login-free JoyUI Game Lobby, fullscreen **System Info Dashboard** (live CPU/GPU/RAM/Battery/HAL telemetry + Shark Nexus module matrix), **Setting Center → Pro Tools** (`Root Scripts`, `Shark Stream Hub`, `Display Emergency Reset`), revived Home **Shark Stream** shortcut, and game library management. |
| **GameDock `v29`** | `com.blackshark.gamedock` | Crash-free in-game tactical HUD (`iPad 4:3`, `Live RTMP`, `PC Stream`, `Scripts`, `Bypass`, `Hunt Mode`, `AntiMistouch`, `CleanRAM`, `Monitor`, `MobaLine`), live `WLAN` + FPS/CPU dial, reorganized 6-tab **GameConfig**, invisible dual-corner triggers, per-game profiles, and JSON config backup. |
| **Moba Line 3-in-1 + Scout Mode** | `com.blackshark.gamesupport` | Pure Java/Kotlin (`0` `.so`) floating toolkit combining **FPS Line** (adjustable crosshair), **MOBA Line**, and **Scout Mode** (real-time GPU tactical magnifier). Unlocked for phones and tablets. |
| **Bullet Comments** | `com.blackshark.barrage` | Floating Danmaku notifications over games with international messaging app support (WhatsApp, Telegram, Discord, Messenger, etc.). |
| **Hydra Core** | `hydra.jar` | Isolated Black Shark library (`/system/framework/hydra.jar`) with zero `miui.*` dependencies. |

### Optional Modular Add-ons *(Selectable via Volume Keys During Flash)*
| Add-on | Package | Size | Description |
| :--- | :--- | :---: | :--- |
| **Shark Stream** *(Live RTMP & PC Stream)* | `com.blackshark.stream` | ~64 KB | Pure Java (`0` `.so`) hardware H.264/AAC RTMP/RTMPS live broadcaster (YouTube, Twitch, Kick, OBS/LAN) with internal game audio, floating `● LIVE` badge, and Wireless ADB (`:5555`) PC Stream controller. |
| **Performance Manager** *(Gamer's Monitor)* | `com.blackshark.performancemaster` | ~24 MB | Isolated `FloatPluginService` (conflict-free on HyperOS) with live CPU load, Big/Little GHz, RAM, FPS, and Wi-Fi latency graph. |
| **Shark Time** *(Manual Recorder)* | `com.blackshark.discovery` | ~9 MB | Floating manual game recorder (`480p / 720p / 1080p / 1080p 60 FPS` + internal stereo audio) with zero pop-ups. **100% 64-bit-only** (`0` `.so`). |
| **Shark Arsenal** *(Peripherals)* | `com.blackshark.bsperipheral` | ~52 MB | Bluetooth FunCooler, headphones, and RGB peripheral companion with in-game GameDock panel. |
| **Shark Chan** *(Live2D Assistant)* | `com.blackshark.sharkman` | ~100 MB | Interactive Unity + Live2D Cubism virtual gaming assistant accessible from the lobby. |

### Reorganized 6-Tab `GameConfig` & Hardware HAL Engines (`shark_rootd.sh v2.0.4`)
1. **`Performance`:** Dynamic Multi-Cluster CPU & Multi-SoC GPU (`Adreno / Mali / MTK`) profiles (**`Eco / Balanced / SolarCore / Ludicrous`**) synced per-game while keeping kernel thermal protection intact.
2. **`Display` *(Unified Visual Suite)*:**
   - Real **Refresh Rate** (`60 / 90 / 120 / 144 Hz`), HyperOS `SurfaceFlinger` **Color Enhancement** (`Bright-colored / Bright / Vivid` + 4-slider color tuning), and **GPU Control Panel** (`Power-saving / Standard / High Quality`).
   - **Resolution & Aspect Ratio:** `Native / 85% / 75% / 65% / 55%` scale + `Per-App | Global WM | iPad 4:3` engine selector + instant `Reset Native Display`.
   - **Hunt Mode:** 5 real-time 4×4 GPU/HWC visual filters (`Dark-Zone Boost`, `High Contrast`, `Thermal Highlight`, `Night Vision`, `Color Invert`) with **Filter Intensity** (`50% / 75% / 100%`) and **Auto-Disable on Exit**.
   - **Scout Mode:** Real-time zero-copy GPU center-screen magnifier (**Zoom `1.5×–4.0×`**, **Lens Size**, **Circle / Rounded Square**, **Cross / Dot / Off Reticle**, **Opacity `60–100%`**) synced bidirectionally with `Moba Line`.
3. **`Touch`:** Real HyperOS `miui.util.ITouchFeature` HAL tuning (auto-detecting HIDL V1/V2 & AIDL V3 via `shark_touch_helper.dex`) for **Sensitivity**, **Following**, **Precision**, **Stability**, **Edge Anti-mistouch**, **Ultra-High Touch Sampling Rate**, and **`HyperOS Edge-Gesture Lock`**, auto-restoring factory defaults on game exit.
4. **`Audio`:** HyperOS Audio HAL game flags, `MiSound` + Android `Equalizer` / `Virtualizer` / `BassBoost` presets (`SuperSurround`, `GameMusic`, `SuperVoices`, `SuperFootstep`), **10-band Equalizer** across speakers/wired/BT, `LowLatency` mode, and `Voice Changer` HAL bridge.
5. **`Network`:** Real **WLAN Low-Latency Mode** (`WIFI_MODE_FULL_LOW_LATENCY` + `cmd wifi force-low-latency-mode`), **Game Data Priority** (low-latency TCP sysctls), and **Background Traffic Limit** (`cmd netpolicy` Data Saver with dynamic active-game + Shark Nexus + `BlackSharkStream` whitelist), cleanly restored on exit.
6. **`Nexus` *(Streamlined Power & Dock System)*:**
   - **Bypass Charging (Multi-PMIC):** Direct power with live `Current · Temp · % · Node` telemetry, **Auto-Enable on USB Game Start**, **Minimum Battery Floor** (`Off / 20–50%` with `+5%` hysteresis), **Thermal Auto-Bypass** (`Off / 40 / 42 / 45°C`), and a **5-layer failsafe** (game exit, USB unplug, low battery, screen off >15s, unconditional boot reset).
   - **Dock Gesture & Nexus System:** Live `● SharkRootD v2.0.4` status, **Trigger Corner**, 3-state **Edge Handle Indicator** (`Subtle / Visible / Hidden`), **Swipe Sensitivity**, and 1-tap **Backup / Restore Config** (`/data/adb/sharkspace_backup.json`).
- **Additional System Protections:** Real HyperOS **`CleanRAM`** engine protecting the active game + all Shark Nexus modules, and automatic **HyperOS 4 Anti-Freeze (`GreezeManager`)** exemption (`RUN_IN_BACKGROUND`, `active` standby bucket, Doze whitelist).

---

## Compatibility

Validated live on:
- **Redmi K40S / POCO F4 (`munch`)** — HyperOS 1 (Android 14 `SDK 34`) & HyperOS 4 (`OS4.0.2.0.XFRIDXM`, Android 17 `SDK 37`, Snapdragon 870)
- **Xiaomi Pad 7 Pro (`muyu`)** — HyperOS 4 (`OS4.0.0.27.XOYCNXM`, Android 17 `SDK 37`, Snapdragon 8s Gen 3 `SM8635`, **64-bit-only**, `3200×2136` `144 Hz`, SukiSU Ultra)

### 64-bit-Only & 16 KB ELF Alignment Matrix
All 9 APKs are aligned with `zipalign -P 16 -f 4` and signed with a unified keystore. **8 of 9 APKs contain zero 4 KB native libraries:**

| APK | Native Libs (`arm64-v8a`) | 16 KB Page Size Ready | 64-bit-Only Ready |
| :--- | :--- | :---: | :---: |
| `BlackSharkGameLauncher` | 6 libs (`64 KB` PT_LOAD) | ✅ Yes | ✅ Yes |
| `BlackSharkGameDock` | 1 lib (`64 KB` PT_LOAD) | ✅ Yes | ✅ Yes |
| `BlackSharkStream` *(Optional)* | None (Pure Java) | ✅ Yes | ✅ Yes |
| `BlackSharkGameSupport` | None (Pure Java/Kotlin) | ✅ Yes | ✅ Yes |
| `BlackSharkBarrage` | None (Pure Java/Kotlin) | ✅ Yes | ✅ Yes |
| `BlackSharkDiscovery` *(Optional)* | None (Pure Java/Kotlin) | ✅ Yes | ✅ Yes |
| `BlackSharkPerformanceMaster` *(Optional)* | 1 lib (`64 KB` PT_LOAD) | ✅ Yes | ✅ Yes |
| `BlackSharkSharkMan` *(Optional)* | 5 libs (`64 KB` PT_LOAD) | ✅ Yes | ✅ Yes |
| `BlackSharkPeripheral` *(Optional)* | 3 × `64 KB` + 4 × `4 KB` DSP/ANC | 🟡 Optional *(skip on strict 16 KB kernels without 4 KB backcompat)* | ✅ Yes |

---

## Installation

### Prerequisites
- **Root Manager:** Magisk `v26+`, KernelSU, or SukiSU Ultra (`arm64-v8a`, Android 10–17 / HyperOS 1–4).
- **Recommended on HyperOS:** LSPosed + **Core Patch** if your ROM enforces strict privileged APK signature checks.

### Flash Steps
1. Download **`SharkNexus-HyperOS-v2.2.zip`** from [Releases](https://github.com/Franciiscodev/sharknexus/releases).
2. Open **Magisk**, **KernelSU**, or **SukiSU Ultra** → **Modules** → **Install from storage** and select the `.zip`.
3. During installation, use the **Volume keys** to choose which optional add-ons to install (`Vol+` = Install / default after 5s timeout, `Vol-` = Skip):
   - *Performance Manager / Compass (~24 MB)*
   - *Shark Chan Live2D Assistant (~100 MB)*
   - *Shark Arsenal Peripherals (~52 MB)*
   - *Shark Time Manual Recorder (~9 MB)*
   - *Shark Stream Live RTMP Add-on (~64 KB, Pure Java)*
4. **Reboot your device.**

> [!TIP]
> **1-Tap OTA Updates:** Once installed, Magisk / KernelSU / SukiSU Ultra automatically tracks `update.json` and notifies you whenever a new Shark Nexus release is published.

> [!NOTE]
> **Upgrading from Shark Space Port `v1.x` / `v2.x`:**
> Shark Nexus keeps the same module ID (`sharkspace_hyperos_port`) so you can flash `v2.2` directly over any previous version without losing your game library or saved profiles.

> [!IMPORTANT]
> **KernelSU / SukiSU Ultra Users (`Unmount modules`):**
> If any `com.blackshark.*` app crashes or fails to load resources on KernelSU / SukiSU Ultra, open your root manager, configure an App Profile for the `com.blackshark.*` packages, and **DISABLE `Unmount modules`** (do **not** grant superuser access to the apps — only keep module mounts visible to their mount namespace).

### Uninstallation
Simply remove/disable **Shark Nexus (HyperOS)** inside Magisk / KernelSU / SukiSU Ultra and reboot. All system overrides (display resolution/DPI, Wireless ADB, touch HAL, network policies, and bypass charging) automatically reset cleanly on boot.

---

## Controls & Quick Shortcuts

- **System Info Dashboard:** Tap the top-left **Shark Nexus Mascot icon** in Shark Nexus Lobby for live CPU/GPU/RAM/Battery/Thermal/HAL telemetry and module status.
- **Shark Stream Quick Launch:** Tap the **Shark Stream** icon directly to the left of **Home** in the bottom navigation bar to open Live RTMP & PC Stream immediately.
- **Open GameDock HUD In-Game:** Swipe inward from either the **top-left** or **top-right** corner, then pull down the bottom white pill to reveal the expanded Area 3 tile rail.
- **HUD `v29` 1-Tap & Long-Press Actions:**
  - **`iPad 4:3`:** Tap to toggle `4:3 ↔ Native`; **long-press** for the quick Display Aspect & Scale picker.
  - **`Live RTMP`:** Tap to Go Live / Stop Live immediately; **long-press** to open `BlackSharkStream` setup.
  - **`PC Stream`:** Tap to toggle Wireless ADB (`:5555`) and auto-copy the `scrcpy` command; **long-press** to jump straight to `BlackSharkStream → PC Stream & Diag`.
  - **`Scripts`:** Tap to open the in-game **Quick Root Scripts** modal (Slots 1–4); **long-press** to open `Setting Center → Pro Tools`.
  - **`Hunt Mode`:** Tap to toggle active visual filter; **long-press** to open the 5-filter GPU/HWC picker.
  - **`CleanRAM`:** Tap to clear background RAM while protecting the active game and all Shark Nexus processes.
  - **`Monitor` / `AntiMistouch` / `WLAN` / `Bypass` / `Balanced` / `Setting`:** Long-press to jump straight into their settings or telemetry dialogs.
- **GameConfig Quick Map:**
  - **`Display`:** Refresh Rate, Color Enhancement, GPU Tuner, Downscaler / iPad 4:3, Hunt Mode, and Scout Mode.
  - **`Touch`:** Touch HAL sliders, Ultra-High Touch Sampling Rate, and HyperOS Edge-Gesture Lock.
  - **`Nexus`:** Bypass Charging (floor/thermal/auto-USB) and Dock Gesture & Backup/Restore.

---

## Credits & Contact

Engineered and maintained by:
- **Telegram:** `@frcdev`
- **QQ:** `@Shark`

*(Also listed inside Shark Nexus → **System Info**.)*

### Disclaimer
Original Shark Space, GameDock, Hydra, and companion assets are property of **Black Shark Technology (Nanchang) Co., Ltd.** This project is a non-commercial community interoperability port provided as-is for rooted HyperOS devices. Always keep a recovery backup before modifying system partitions.

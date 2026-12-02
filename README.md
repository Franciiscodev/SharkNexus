<p align="center">
  <img src="image/shark_nexus.png" alt="Shark Nexus for HyperOS" width="200" />
</p>

<h1 align="center">Shark Nexus for HyperOS</h1>

<p align="center">
  <a href="module_build/module.prop"><img src="https://img.shields.io/badge/version-v2.5--nexus-00D766?style=for-the-badge" alt="Version" /></a>
  <a href="#compatibility"><img src="https://img.shields.io/badge/HyperOS-1%20%7C%202%20%7C%203%20%7C%204-2979FF?style=for-the-badge" alt="HyperOS" /></a>
  <a href="#compatibility"><img src="https://img.shields.io/badge/Android-14%20%E2%80%93%2017-3DDC84?style=for-the-badge" alt="Android" /></a>
  <a href="#installation"><img src="https://img.shields.io/badge/Magisk%20%7C%20KernelSU%20%7C%20SukiSU%20Ultra-black?style=for-the-badge" alt="Root" /></a>
  <a href="https://t.me/sharknexus"><img src="https://img.shields.io/badge/Telegram-t.me%2Fsharknexus-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Telegram Channel" /></a>
</p>

<p align="center">
  <strong>The complete Black Shark gaming suite & real-time Graphics Engine for rooted Xiaomi, POCO & Redmi devices running HyperOS 1–4.</strong><br />
  <a href="#key-features">Features</a> · <a href="#installation">Installation</a> · <a href="#quick-controls">Quick Controls</a> · <a href="CHANGELOG.md">Changelog</a> · <a href="https://t.me/sharknexus">Telegram Channel</a>
</p>

---

**Shark Nexus** brings the Black Shark gaming lobby, tactical in-game overlay (**GameDock**), live **Frame Generation & Upscaling**, real-time **3D Visual Filters**, **Bypass Charging**, **iPad 4:3 View**, and **Live RTMP / PC Streaming** to HyperOS phones and tablets — all in one modular package.

It is built to stay **safe and non-invasive**: it never replaces your system Settings, Security Center, or HyperOS framework, starts completely clean after every reboot, and automatically restores stock settings when you exit a game or uninstall the module.

> 📋 Looking for full version-by-version release notes? Check the [**Changelog (`CHANGELOG.md`)**](CHANGELOG.md).
> 💬 Join our official Telegram channel for releases, custom `.cube` LUTs, and community news: [**t.me/sharknexus**](https://t.me/sharknexus).

---

## Key Features

### 1. Shark Nexus Graphics Engine (`v0.8`)
Per-game visual enhancements that stay completely idle (`0` impact) on apps where you don't enable them:
- **Frame Generation (`2× / 3× / 4×`):** Smooths supported **Vulkan & OpenGL ES** games up to your screen's refresh rate (`120 / 144 Hz`) with optical-flow motion interpolation and built-in HUD protection so menus, text, and minimaps stay crisp.
- **HUD-Clean Vulkan (`Lapis`):** Separates the 3D game world from the HUD in Vulkan games — keeping UI elements completely clean during frame generation and visual filters, and unlocking real 3D Depth effects.
- **Upscaling & Texture Tuning:** Choose between **Snapdragon SGSR 1** (sharp spatial upscaling) or **SGSR 2 Temporal** (smooth anti-aliased upscaling), plus **Anisotropic Filtering (up to 16×)**, **Texture LOD Bias**, and **Adaptive 3D VRS**.
- **Live Shader Filters & 3D LUTs:**
  - **Presets & Custom Sliders:** `Vivid`, `HDR Gaming`, `Night Vision`, `Cinema`, `Colorblind` (`Protan / Deutan / Tritan`), or fine-tune Exposure, Contrast, Saturation, Vibrance, Sharpen, Clarity, Vignette, and Film Grain live in-game.
  - **3D LUT Color Grading:** 4 built-in cinematic looks (`Teal / Orange`, `Cyberpunk`, `Warm Film`, `Tactical`) plus support for your own **`.cube`** files placed in `/sdcard/SharkNexus/LUTs/`.
  - **6 Stylised FX:** `Tilt-Shift`, `Painterly`, `Watercolor`, `Old Film`, `Retro CRT`, and `Halftone`.
  - **4 Depth-Aware 3D FX *(Vulkan)*:** Real depth-based **`Depth AO`** (ambient shadows), **`Depth Fog`**, **`Auto-Focus Bokeh DoF`**, and **`Depth Outlines`**.
  - **Splitscreen Before / After:** Compare the original game (left) vs. your live effects (right) with a crisp green divider line.
- **Built-In Safety:** Automatic crash protection disables any misbehaving effect on the next launch, and competitive online games display an anti-cheat reminder since graphics layers are strictly opt-in.

### 2. Tactical In-Game Overlay (`GameDock`) & 6-Tab `GameConfig`
Swipe inward from the top corners inside any game to access live controls and per-game profiles:
- **Performance:** Switch between **`Eco`**, **`Balanced`**, **`SolarCore`**, and **`Ludicrous`** profiles without touching kernel thermal safety limits.
- **Display:** Everything visual in one place — **Shark Nexus Graphics**, **Live Filters**, **Refresh Rate (`60–144 Hz`)**, **Resolution Scale (`55–100%`)**, **iPad 4:3 View**, **Hunt Mode** (5 tactical high-contrast filters), and **Scout Mode** (live center-screen zoom lens).
- **Touch:** Real HyperOS touch sensitivity, precision, edge anti-mistouch, high touch sampling rate, and **HyperOS Edge-Gesture Lock** (blocks accidental swipe-back gestures without switching away from full-screen navigation).
- **Audio:** Gaming sound presets (`SuperSurround`, `GameMusic`, `SuperVoices`, `SuperFootstep`), **10-band Equalizer**, Low-Latency mode, and Voice Changer.
- **Network:** Wi-Fi Low-Latency mode, game traffic priority, and background data limiter that automatically restores on exit.
- **Nexus (Power & System):**
  - **Bypass Charging:** Powers your phone directly from the charger while gaming to reduce heat and battery wear, with **Auto-Enable on USB**, **Minimum Battery Floor (`20–50%`)**, **Thermal Auto-Bypass (`40 / 42 / 45°C`)**, and automatic safety shutoffs (unplug, game exit, screen off, reboot).
  - **Dock Customization & Backup:** Corner trigger position, handle visibility, and 1-tap config backup/restore.

### 3. Live Streaming, PC Mirroring & Utilities
- **Shark Stream *(Live RTMP & PC Stream)*:** Stream directly to **YouTube Live, Twitch, Kick, or OBS** in `720p30 / 720p60 / 1080p60` with **internal game audio** and a floating **`● LIVE`** pill — plus 1-tap **Wireless PC Stream** (`scrcpy`) with automatic disconnect on Wi-Fi drop or screen off.
- **System Info Dashboard:** Tap the top-left **Shark Nexus Mascot** in the lobby to check live CPU/GPU clocks, RAM, battery temperature/current, and module status.
- **Custom Root Scripts (`Pro Tools`):** Run up to 4 personal scripts right from the in-game overlay or automate per-game start/stop hooks.
- **CleanRAM & Bullet Comments:** Free background memory without killing your game, and view floating notifications from WhatsApp, Telegram, Discord, and more.

---

## Screenshots

<details>
<summary><strong>Click to expand real device showcase (HyperOS 4 · Android 17)</strong></summary>
<br />

| Shark Nexus Home Lobby | GameDock HUD (In-Game) |
| :---: | :---: |
| <img src="image/screenshots/01_home_lobby.jpg" alt="Shark Nexus Home Lobby" width="100%" /> | <img src="image/screenshots/02_hud_v29.jpg" alt="GameDock HUD" width="100%" /> |
| **System Info Dashboard** | **Setting Center → Shortcut Settings** |
| <img src="image/screenshots/03_system_info.jpg" alt="System Info Dashboard" width="100%" /> | <img src="image/screenshots/04_shortcut_settings.jpg" alt="Shortcut Settings" width="100%" /> |
| **Shark Stream (Live RTMP & PC Stream)** | **GameDock Game-Start Launch Banner** |
| <img src="image/screenshots/05_shark_stream.jpg" alt="Shark Stream Hub" width="100%" /> | <img src="image/screenshots/06_gamedock_banner.jpg" alt="GameDock Launch Banner" width="100%" /> |

</details>

---

## What's Included

### Core Suite *(Always Installed)*
| Module | What it does |
| :--- | :--- |
| **Shark Nexus Lobby** | Clean login-free Black Shark game launcher, fullscreen **System Info** dashboard, **Pro Tools**, and **Shark Stream** shortcut. |
| **GameDock** | In-game tactical overlay, quick tiles (`Frame Gen`, `iPad 4:3`, `Live RTMP`, `PC Stream`, `Bypass`, `Hunt Mode`, `Scripts`, `CleanRAM`), and 6-tab **GameConfig**. |
| **Moba Line + Scout Mode** | Floating FPS crosshair, MOBA line guides, and real-time tactical zoom lens for phones and tablets. |
| **Bullet Comments** | Floating Danmaku notifications over games for international messaging apps. |

### Optional Add-ons *(Choose with Volume Keys During Install)*
| Add-on | Size | What it does |
| :--- | :---: | :--- |
| **Shark Nexus Graphics Engine** | ~1.4 MB | Vulkan & OpenGL ES Frame Generation, SGSR 1 & 2, Lapis HUD-Clean & Depth 3D FX, 3D LUTs, and Live Filters. |
| **Shark Stream** | ~64 KB | Live RTMP/RTMPS game streaming with internal audio + Wireless PC Stream hub. |
| **Performance Manager** | ~24 MB | Floating real-time FPS, CPU, RAM, and Wi-Fi latency monitor. |
| **Shark Time** | ~9 MB | Manual floating screen recorder (up to `1080p 60 FPS` + internal stereo audio). |
| **Shark Arsenal** | ~52 MB | Black Shark Bluetooth FunCooler, headset, and RGB accessory companion *(optional — skip if you don't own Black Shark accessories)*. |
| **Shark Chan** | ~100 MB | Interactive Live2D virtual gaming assistant in the lobby. |

---

## Compatibility

- **OS:** Xiaomi **HyperOS 1, 2, 3 & 4** (Android 14–17) — phones and tablets.
- **Architecture:** `arm64-v8a` — fully ready for modern **64-bit-only** devices and **16 KB page-size** kernels.
- **Root Managers:** **Magisk (`v26+`)**, **KernelSU**, and **SukiSU Ultra**.
- **Tested on:** POCO F4 / Redmi K40S (`munch`, HyperOS 1 & 4) and Xiaomi Pad 7 Pro (`muyu`, HyperOS 4, 64-bit-only, 144 Hz).

---

## Installation

### Requirements
- **Magisk `v26+`**, **KernelSU**, or **SukiSU Ultra**.
- **Zygisk** *(built-in Magisk Zygisk, Zygisk Next, or ReZygisk)* — only needed if you want **OpenGL ES** Frame Generation (Vulkan Frame Gen works even without Zygisk).
- **LSPosed + Core Patch** *(recommended on HyperOS)* if your ROM enforces strict signature checks on system apps.

### How to Install
1. Download **`SharkNexus-HyperOS-v2.5.zip`** from [**Releases**](https://github.com/Franciiscodev/sharknexus/releases) (or via [**t.me/sharknexus**](https://t.me/sharknexus)).
2. Open **Magisk**, **KernelSU**, or **SukiSU Ultra** → **Modules** → **Install from storage** and select the `.zip`.
3. During installation, use the **Volume keys** to pick optional add-ons (`Vol+` = Yes / auto-selected after 5s, `Vol-` = Skip):
   - *Performance Manager (~24 MB)*
   - *Shark Chan Live2D Assistant (~100 MB)*
   - *Shark Arsenal Peripherals (~52 MB)*
   - *Shark Time Recorder (~9 MB)*
   - *Shark Stream Add-on (~64 KB)*
   - *Shark Nexus Graphics Engine (~1.4 MB)*
4. **Reboot your device.**

> [!TIP]
> **1-Tap Updates & Safe Upgrades:** Flashing a newer version directly over an older Shark Nexus install preserves your game list and saved profiles. Future updates also appear automatically in your root manager.

> [!IMPORTANT]
> **KernelSU / SukiSU Ultra Tip:**
> If any Black Shark app doesn't open properly, go to your root manager's **App Profiles**, select the `com.blackshark.*` apps, and **turn OFF `Unmount modules`** (do **not** grant them root access — just disable unmount).

### How to Uninstall
Remove or disable **Shark Nexus (HyperOS)** in Magisk / KernelSU / SukiSU Ultra and reboot. Everything automatically resets back to stock on boot.

---

## Quick Controls

- **Open GameDock In-Game:** Swipe inward from the top-left or top-right corner, then pull down the bottom pill to reveal all quick tiles.
- **1-Tap & Long-Press HUD Tiles:**
  - **`Frame Gen`:** Tap to toggle Frame Generation on/off (shows live FPS); **long-press** for quick Multiplier (`2×–4×`), Method, Filter, 3D LUT & Splitscreen picker.
  - **`iPad 4:3`:** Tap to toggle `4:3 ↔ Native`; **long-press** for Resolution Scale & Aspect Ratio picker.
  - **`Live RTMP`:** Tap to Go Live / Stop; **long-press** to open stream settings.
  - **`PC Stream`:** Tap to toggle Wireless ADB & copy the `scrcpy` command; **long-press** for PC Stream settings.
  - **`Hunt Mode` / `Scripts` / `Bypass` / `Monitor` / `CleanRAM`:** Tap to toggle or run; **long-press** for quick settings.
- **System Info & Stream from Lobby:** Tap the top-left **Shark Nexus Mascot** for live system stats, or tap **Shark Stream** next to **Home** on the bottom bar.

---

## Community, Credits & Disclaimer

- **Official Telegram Channel:** [**t.me/sharknexus**](https://t.me/sharknexus)
- **Maintainers:** Telegram `@frcdev` · QQ `@Shark`
- **Graphics Engine Credits:** Built upon open-source FrameFX / AFME / Luwes / Lapis / Kelir foundations by **IRedDragonICY** and **Qualcomm Snapdragon Game Super Resolution (SGSR)**.
- **Full Release History:** [**`CHANGELOG.md`**](CHANGELOG.md)

### Disclaimer
Original Shark Space, GameDock, and companion assets belong to **Black Shark Technology (Nanchang) Co., Ltd.** This project is a non-commercial community port provided as-is for rooted HyperOS devices. Always keep a backup before flashing root modules.

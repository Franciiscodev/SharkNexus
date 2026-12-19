<p align="center">
  <img src="image/shark_nexus.png" alt="Shark Nexus" width="200" />
</p>

<h1 align="center">Shark Nexus (HyperOS & AOSP)</h1>

<p align="center">
  <a href="https://github.com/Franciiscodev/sharknexus/releases"><img src="https://img.shields.io/badge/version-v3.0--nexus-00D766?style=for-the-badge" alt="Version v3.0-nexus" /></a>
  <a href="#compatibility"><img src="https://img.shields.io/badge/ROMs-HyperOS%201--4%20%7C%20AOSP-2979FF?style=for-the-badge" alt="HyperOS 1-4 and AOSP" /></a>
  <a href="#compatibility"><img src="https://img.shields.io/badge/Android-14%20%E2%80%93%2017-3DDC84?style=for-the-badge" alt="Android 14-17" /></a>
  <a href="#features"><img src="https://img.shields.io/badge/Languages-EN%20%7C%20PT--BR%20%7C%20%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87%20%7C%20RU-1F2428?style=for-the-badge" alt="Languages" /></a>
  <a href="https://t.me/sharknexus"><img src="https://img.shields.io/badge/Telegram-t.me%2Fsharknexus-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Telegram Channel" /></a>
</p>

<p align="center">
  <strong>The Black Shark gaming suite & real-time Graphics Engine for rooted HyperOS & AOSP devices.</strong><br />
  <a href="#features">Features</a> · <a href="#downloads">Downloads</a> · <a href="#screenshots">Screenshots</a> · <a href="#installation">Installation</a> · <a href="#graphics-engine-source--credits">Credits</a> · <a href="CHANGELOG.md">Changelog</a>
</p>

---

**Shark Nexus** brings the Black Shark gaming lobby, tactical in-game overlay (**GameDock**), live **Frame Generation & Upscaling**, real-time **Visual Filters**, **Bypass Charging**, **iPad 4:3 View**, and **Live Streaming** to rooted **HyperOS** and **AOSP** phones and tablets.

It stays clean and non-invasive: your system Settings, Security Center, and ROM framework remain untouched, and all temporary game tweaks reset automatically when you exit a game, reboot, or uninstall the module.

> 💬 Join the official Telegram channel for updates, custom `.cube` LUTs, and community support: [**t.me/sharknexus**](https://t.me/sharknexus)  
> ⚡ Want **only** the standalone Frame Generation engine (plus full open-source code)? Check out [**Shark Nexus FG**](https://github.com/Franciiscodev/SharkNexus-FG).

---

## Features

### Gaming Lobby & In-Game Overlay (`GameDock`)
- **Non-Blocking Corner Swipe:** Swipe inward from the top corners inside any game without blocking top-corner buttons.
- **Per-Game Profiles (`GameConfig`):** Tune **Performance** (`Eco`, `Balanced`, `SolarCore`, `Ludicrous`), **Refresh Rate (`60–144 Hz`)**, **Resolution Scale**, **iPad 4:3 View**, **Touch Sensitivity & Edge-Gesture Lock**, **Audio EQ**, and **Network Priority** per game.
- **Tactical Tools & Next-Gen HUD:** Floating crosshair & MOBA line guides, **Scout Mode** center-screen zoom lens, **Hunt Mode** high-contrast filters, upgraded **Telemetry HUD** (`Pill`, `Bar`, `Rings`, `Graph` with `10+` live metrics), **Shark Time** instant replay (`480p–Native`, `30–120 FPS`, Game/Mic mix), **Bullet Comments**, and **CleanRAM**.

### Shark Nexus Graphics Engine *(Snapdragon / Adreno)*
Strictly opt-in per game (zero overhead where disabled) and automatically skipped on non-Adreno devices (keeping native Color Enhancement on MediaTek, Pixel, and Exynos):
- **Frame Generation (`2× / 3× / 4×`):** Boosts supported **Vulkan & OpenGL ES** games up to your display's refresh rate (`120 / 144 Hz`) with HUD protection so menus, text, and minimaps stay sharp.
- **Upscaling & Sharpening:** **Snapdragon SGSR 1 & SGSR 2**, Anisotropic Filtering (up to `16×`), Texture LOD Bias, and Adaptive VRS.
- **Live Filters, 3D LUTs & Depth FX:** Built-in presets (`Vivid`, `HDR Gaming`, `Night Vision`, `Cinema`, `Colorblind`), custom sliders, stylised filters (`Retro CRT`, `Old Film`, `Watercolor`, etc.), **`.cube` 3D LUTs** (`/sdcard/SharkNexus/LUTs/`), Vulkan **Depth 3D FX** (`AO`, `Fog`, `Bokeh DoF`, `Outlines`), and **Splitscreen Before/After**.
- **Built-In Safety:** Automatic crash protection disables any misbehaving effect on the next launch.

> [!TIP]
> **Smart Auto Mode:** On **Adreno 7xx+** GPUs (Snapdragon 8 Gen 2 / 3 / 8s Gen 3 / 8s Gen 4), **`Auto`** now automatically routes to **`Motion`** (with **`Luwes`** fallback) for crash-free Frame Generation across both Vulkan and OpenGL ES.

### Power, Streaming & Utilities
- **Bypass Charging:** Power your device directly from the charger while gaming to reduce heat and battery wear (supports HyperOS `qcom-battery` and Xiaomi MCA `SM8735+` stock kernels), with battery floor, thermal auto-bypass, and automatic shutoff on exit, unplug, or reboot.
- **Shark Stream:** Stream directly to **YouTube, Twitch, Kick, or OBS** in up to `1080p60` with internal game audio, or launch 1-tap **Wireless PC Stream** (`scrcpy`).
- **System Info & Custom Scripts:** Live CPU/GPU/RAM/battery dashboard in the lobby, up to 4 custom scripts in-game, and built-in GitHub update checks.
- **Multi-Language & Privacy-First:** Automatically follows your system language (**English**, **Português**, **简体中文**, **Русский**) with unnecessary Contacts, Phone, Call Log, and Location permission requests removed.

---

## Downloads

Two packages are published on [**GitHub Releases**](https://github.com/Franciiscodev/sharknexus/releases) — choose the one that fits your needs:

| Edition | File | Size | Includes |
| :--- | :--- | :---: | :--- |
| **Lite *(Recommended)*** | `SharkNexus-v3.0-Lite.zip` | ~139 MB | Complete Shark Nexus suite **without Shark Chan** |
| **Full** | `SharkNexus-v3.0.zip` | ~222 MB | Complete Shark Nexus suite **+ Shark Chan** Live2D assistant (~100 MB) |

> During installation, you can also use the **Volume keys** (`Vol+` = Install, `Vol-` = Skip) to pick optional add-ons such as **Performance Manager**, **Shark Arsenal** (Black Shark Bluetooth accessories), **Shark Time** (screen recorder), **Shark Stream**, and **Graphics Engine**.

---

## Screenshots

| Shark Nexus Game Lobby | GameDock In-Game HUD |
| :---: | :---: |
| <img src="image/screenshots/lobby.png" alt="Shark Nexus Game Lobby" width="100%" /> | <img src="image/screenshots/hud.png" alt="GameDock In-Game HUD" width="100%" /> |

<details>
<summary><strong>Click to view 10 more screenshots (Xiaomi Pad 7 Pro · HyperOS 4 · Android 17)</strong></summary>
<br />

| Welcome Screen | System Info Dashboard |
| :---: | :---: |
| <img src="image/screenshots/welcome.png" alt="Welcome Screen" width="100%" /> | <img src="image/screenshots/info.png" alt="System Info Dashboard" width="100%" /> |
| **GameConfig · Display & Frame Generation** | **Live Filters, 3D LUTs & Depth 3D FX** |
| <img src="image/screenshots/display.png" alt="GameConfig Display and Frame Generation" width="100%" /> | <img src="image/screenshots/filters.png" alt="Live Filters, 3D LUTs and Depth 3D FX" width="100%" /> |
| **Touch Tuning & Edge-Gesture Lock** | **Nexus · Bypass Charging & Dock Gestures** |
| <img src="image/screenshots/touch.png" alt="Touch Tuning and Edge-Gesture Lock" width="100%" /> | <img src="image/screenshots/others.png" alt="Bypass Charging and Dock Gestures" width="100%" /> |
| **Shark Stream (Live RTMP & PC Stream)** | **Pro Tools & Custom Scripts** |
| <img src="image/screenshots/stream.png" alt="Shark Stream Hub" width="100%" /> | <img src="image/screenshots/tools.png" alt="Pro Tools and Custom Scripts" width="100%" /> |
| **Setting Center · Gamer Studio** | **Shark Chan Assistant *(Full Edition)*** |
| <img src="image/screenshots/settings.png" alt="Setting Center" width="100%" /> | <img src="image/screenshots/chan.png" alt="Shark Chan Assistant" width="100%" /> |

</details>

---

## Compatibility

- **System:** **Xiaomi HyperOS 1–4** & **AOSP Custom ROMs** (LineageOS, crDroid, Evolution X, Project Infinity X, PixelOS, etc.) — Android 14–17 (`arm64-v8a`)
- **Root:** **KernelSU** or **Magisk (`v26+`)**
- **Zygisk** *(Magisk Zygisk, Zygisk Next, or ReZygisk)*: Optional — only required for **OpenGL ES** Frame Generation (**64-bit Vulkan** Frame Gen works without Zygisk).
- **LSPosed + Core Patch:** Recommended on HyperOS if your ROM enforces strict system app signature checks.

---

## Installation

1. Download **`SharkNexus-v3.0-Lite.zip`** or **`SharkNexus-v3.0.zip`** from [**Releases**](https://github.com/Franciiscodev/sharknexus/releases).
2. Open **Magisk**, **KernelSU** → **Modules** → **Install from storage** and flash the `.zip`.
3. Follow the on-screen **Volume key** prompts to include or skip optional add-ons *(auto-selects Yes after 5s)*.
4. **Reboot your device.**

> [!IMPORTANT]
> **KernelSU users:** If any Black Shark app doesn't open, go to **App Profiles** in your root manager, select the `com.blackshark.*` apps, and turn **OFF `Unmount modules`** (do **not** grant them root access).

**To uninstall:** Remove or disable **Shark Nexus (HyperOS / AOSP)** in your root manager and reboot — everything restores back to stock automatically.

---

## Graphics Engine Source & Credits

The real-time Frame Generation & Graphics Engine powering Shark Nexus is available as a standalone open-source project:

- **Standalone Engine & Source Code:** [**Shark Nexus FG (`Franciiscodev/SharkNexus-FG`)**](https://github.com/Franciiscodev/SharkNexus-FG) — full FrameFX / AFME source code, HyperOS integration, `NOTICE`, `CREDITS.md`, and `CHANGES.md`.
- **AFME Foundation:** [**IRedDragonICY**](https://github.com/IRedDragonICY) (Apache-2.0) — optical-flow & frame-generation architecture.
- **FrameFX Foundation:** **Yasvara** — graphics layer pipeline & concepts.
- **Upscaling:** **Qualcomm** — Snapdragon Game Super Resolution (SGSR).
- **Original Gaming Suite Assets:** **Black Shark Technology (Nanchang) Co., Ltd.** *(unofficial, non-commercial community port for rooted HyperOS & AOSP devices)*.
- **Maintainers:** Telegram `@frcdev` · QQ `@Shark` · [**t.me/sharknexus**](https://t.me/sharknexus)

> Provided as-is for community use. Always keep a backup before flashing root modules.

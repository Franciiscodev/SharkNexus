#!/system/bin/sh
# Shark Nexus (JoyUI -> HyperOS 1-4 / Android 14-17) — Magisk / KernelSU / SukiSU Modular Installer (v2.5-nexus)

ui_print "================================================"
ui_print "  Shark Nexus for HyperOS (v2.5-nexus)          "
ui_print "  Android 14-17 | 64-bit-Only | 16 KB ELF Ready "
ui_print "  Graphics Engine v0.8 (DepthFX + SGSR2 + Lapis)"
ui_print "  Credits: TG @frcdev  |  QQ @Shark             "
ui_print "================================================"

if [ "$ARCH" != "arm64" ]; then
  abort "! Incompatible architecture ($ARCH). arm64 required."
fi

if [ "$API" -lt 29 ]; then
  abort "! Incompatible Android API ($API). Android 10+ (API >= 29) required."
fi

ui_print "- Device: $(getprop ro.product.model) ($(getprop ro.product.device))"
ui_print "- Android API: $API | Arch: $ARCH"

# Helper de selecao por teclas de volume (timeout 5s -> padrao: SIM / instalar tudo)
choose_yes_default() {
  prompt="$1"
  ui_print " "
  ui_print "  $prompt"
  ui_print "  [Vol+] YES (default in 5s)   |   [Vol-] NO (skip)"
  if command -v timeout >/dev/null 2>&1 && command -v getevent >/dev/null 2>&1; then
    ev="$(timeout 5 getevent -lqc 1 2>/dev/null | grep -E 'KEY_VOLUMEUP|KEY_VOLUMEDOWN')"
    case "$ev" in
      *KEY_VOLUMEDOWN*)
        ui_print "  -> Skipped (Vol-)"
        return 1
        ;;
      *KEY_VOLUMEUP*)
        ui_print "  -> Selected YES (Vol+)"
        return 0
        ;;
      *)
        ui_print "  -> Timeout: Installing by default (YES)"
        return 0
        ;;
    esac
  fi
  return 0
}

ui_print "- Installing Core Suite: hydra.jar, GameLauncher (System Info + Pro Tools), GameDock v31 (HUD Frame Gen + Clean Display Suite), Moba Line 3-in-1 (Scout Mode), Bullet Comments, shark_touch_helper.dex & shark_rootd.sh v2.3.0..."

# Selecao modular de add-ons pesados (em modo nao-interativo instala tudo em 5s)
if [ -d "$MODPATH/system/priv-app/BlackSharkPerformanceMaster" ]; then
  if ! choose_yes_default "Install Performance Manager / Compass (~24 MB)?"; then
    rm -rf "$MODPATH/system/priv-app/BlackSharkPerformanceMaster"
  fi
fi

if [ -d "$MODPATH/system/priv-app/BlackSharkSharkMan" ]; then
  if ! choose_yes_default "Install Shark Chan Live2D Assistant (~100 MB)?"; then
    rm -rf "$MODPATH/system/priv-app/BlackSharkSharkMan"
  fi
fi

if [ -d "$MODPATH/system/priv-app/BlackSharkPeripheral" ]; then
  if ! choose_yes_default "Install Shark Arsenal Peripherals (~52 MB)?"; then
    rm -rf "$MODPATH/system/priv-app/BlackSharkPeripheral"
  fi
fi

if [ -d "$MODPATH/system/priv-app/BlackSharkDiscovery" ]; then
  if ! choose_yes_default "Install Shark Time Manual Recorder (~9 MB)?"; then
    rm -rf "$MODPATH/system/priv-app/BlackSharkDiscovery"
  fi
fi

# [SHARK-PATCH] v2.0-phase10 (Onda 3): Optional pure-Java Live RTMP Streaming Add-on (~60 KB, 0 .so)
if [ -d "$MODPATH/system/priv-app/BlackSharkStream" ]; then
  if ! choose_yes_default "Install Shark Stream Live RTMP Add-on (~60 KB, Pure Java)?"; then
    rm -rf "$MODPATH/system/priv-app/BlackSharkStream"
  fi
fi

# [SHARK-PATCH] v2.5-nexus (Fase 16C / v0.8): Optional Shark Nexus Graphics Engine (Vulkan+GLES FG, Lapis Depth/HUD-Clean, Depth FX, SGSR 2 Temporal, 3D LUT & Kelir FX)
if [ -d "$MODPATH/afme_vulkan" ] || [ -d "$MODPATH/afme_gles" ]; then
  if ! choose_yes_default "Install Shark Nexus Graphics Engine v0.8 (VK+GLES FG, Lapis Depth, Depth FX, SGSR 2 & 3D LUT ~1.4 MB)?"; then
    rm -rf "$MODPATH/afme_vulkan" "$MODPATH/afme_gles" "$MODPATH/zygisk"
  fi
fi

# [SHARK-PATCH] v1.7-hyperos4: BlackSharkDiscovery is now 100% pure 64-bit-only compatible (zero 32-bit .so libs)

# Permissoes seguras padrao Magisk/KSU/SukiSU
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm_recursive "$MODPATH/system/priv-app" 0 0 0755 0644
set_perm_recursive "$MODPATH/system/framework" 0 0 0755 0644
set_perm_recursive "$MODPATH/system/etc/permissions" 0 0 0755 0644
[ -d "$MODPATH/afme_vulkan" ] && set_perm_recursive "$MODPATH/afme_vulkan" 0 0 0755 0644 u:object_r:system_lib_file:s0
[ -d "$MODPATH/afme_gles" ] && set_perm_recursive "$MODPATH/afme_gles" 0 0 0755 0644 u:object_r:system_lib_file:s0
[ -d "$MODPATH/zygisk" ] && set_perm_recursive "$MODPATH/zygisk" 0 0 0755 0644
[ -f "$MODPATH/post-fs-data.sh" ] && set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/shark_rootd.sh" 0 0 0755
[ -f "$MODPATH/shark_touch_helper.dex" ] && set_perm "$MODPATH/shark_touch_helper.dex" 0 0 0644

ui_print "------------------------------------------------"
ui_print "  Core Patch + LSPosed recommended on HyperOS.  "
ui_print "  KernelSU / SukiSU Ultra: enable Zygisk Next / "
ui_print "  ReZygisk for OpenGL ES Frame Generation, and  "
ui_print "  disable 'Unmount modules' for com.blackshark.*"
ui_print "  Bypass Charging + Graphics Engine failsafes ON"
ui_print "================================================"

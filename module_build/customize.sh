#!/system/bin/sh
# Shark Nexus (JoyUI -> HyperOS 1-4 & AOSP / Android 14-17) — Magisk / KernelSU / SukiSU Modular Installer (v3.0-nexus)

ui_print "================================================"
ui_print "  Shark Nexus Universal (v3.0-nexus)            "
ui_print "  HyperOS 1-4 & AOSP | Android 14-17 | 16 KB ELF"
ui_print "  EN/PT/ZH/RU i18n | Privacy-Hardened | C++ Telemd"
ui_print "  Credits: TG @frcdev  |  @Shark                "
ui_print "================================================"

if [ "$ARCH" != "arm64" ]; then
  abort "! Incompatible architecture ($ARCH). arm64 required."
fi

if [ "$API" -lt 29 ]; then
  abort "! Incompatible Android API ($API). Android 10+ (API >= 29) required."
fi

ROM_FLAVOR="AOSP"
if [ -n "$(getprop ro.mi.os.version.name 2>/dev/null)" ] || [ -n "$(getprop ro.miui.ui.version.name 2>/dev/null)" ] || [ -f /system_ext/framework/miui-framework.jar ] || [ -f /system/framework/miui-framework.jar ]; then
  ROM_FLAVOR="HyperOS / MIUI"
fi
ui_print "- Device: $(getprop ro.product.model) ($(getprop ro.product.device))"
ui_print "- ROM Flavor: $ROM_FLAVOR | Android API: $API | Arch: $ARCH"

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

ui_print "- Installing Core Suite: Shark Nexus Lobby, GameDock, Moba Line + Scout Mode, Bullet Comments & root services..."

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

# [SHARK-PATCH] v2.6-nexus: Auto-detect Snapdragon/Adreno GPU; skip Graphics Engine on Mali/Pixel/Exynos while preserving legacy Color Enhancement
IS_ADRENO=0
if [ -d /sys/class/kgsl/kgsl-3d0 ]; then
  IS_ADRENO=1
else
  egl_prop="$(getprop ro.hardware.egl 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  hw_prop="$(getprop ro.hardware 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  soc_prop="$(getprop ro.soc.manufacturer 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  case "$egl_prop" in *adreno*) IS_ADRENO=1 ;; esac
  case "$hw_prop" in *qcom*|*qualcomm*) IS_ADRENO=1 ;; esac
  case "$soc_prop" in *qti*|*qualcomm*) IS_ADRENO=1 ;; esac
  case "$egl_prop" in *mali*|*powervr*|*immortalis*) IS_ADRENO=0 ;; esac
fi

if [ -d "$MODPATH/afme_vulkan" ] || [ -d "$MODPATH/afme_gles" ]; then
  if [ "$IS_ADRENO" -ne 1 ]; then
    ui_print " "
    ui_print "- Non-Adreno GPU detected — skipping Shark Nexus Graphics Engine (native Color Enhancement preserved)."
    rm -rf "$MODPATH/afme_vulkan" "$MODPATH/afme_gles" "$MODPATH/zygisk"
    rm -f /data/local/debug/gles/libAFME_layer.so 2>/dev/null
  else
    if ! choose_yes_default "Install Shark Nexus Graphics Engine (Frame Gen, SGSR 2, Live Filters & 3D LUT ~1.4 MB)?"; then
      rm -rf "$MODPATH/afme_vulkan" "$MODPATH/afme_gles" "$MODPATH/zygisk"
      rm -f /data/local/debug/gles/libAFME_layer.so 2>/dev/null
    fi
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
[ -d "$MODPATH/zygisk" ] && set_perm_recursive "$MODPATH/zygisk" 0 0 0755 0755 u:object_r:system_lib_file:s0
[ -f "$MODPATH/post-fs-data.sh" ] && set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/shark_rootd.sh" 0 0 0755
[ -d "$MODPATH/shark_rootd.d" ] && set_perm_recursive "$MODPATH/shark_rootd.d" 0 0 0755 0644
[ -d "$MODPATH/bin" ] && set_perm_recursive "$MODPATH/bin" 0 0 0755 0755
[ -f "$MODPATH/shark_touch_helper.dex" ] && set_perm "$MODPATH/shark_touch_helper.dex" 0 0 0644

# [SHARK-PATCH] v2.6-nexus: Invalidate stale PackageManager cache for BlackShark* priv-apps so updated APKs
# are always re-parsed on boot (KernelSU Hybrid Mount / EROFS images can expose epoch mtimes older than package_cache)
rm -rf /data/system/package_cache/*/BlackShark* /data/system/package_cache/*/com.blackshark.* 2>/dev/null

ui_print "------------------------------------------------"
ui_print "  Core Patch + LSPosed recommended on HyperOS.  "
ui_print "  KernelSU / SukiSU Ultra: enable Zygisk Next / "
ui_print "  ReZygisk for OpenGL ES Frame Generation, and  "
ui_print "  disable 'Unmount modules' for com.blackshark.*"
ui_print "  Bypass Charging + Graphics Engine failsafes ON"
ui_print "================================================"

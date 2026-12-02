#!/system/bin/sh
# [SHARK-PATCH] v2.3-nexus (Fase 15 / v0.6): Shark Nexus Graphics Engine (Vulkan + OpenGL ES AFME v0.5)
# Boot-safe post-fs-data setup:
#   1. Mounts /product/lib64 overlay with libVkLayer_AFME.so (OEM implicit Vulkan layer, 0 ns passthrough when disarmed).
#   2. Copies libAFME_layer.so as a REAL file into /data/local/debug/gles/ (HyperOS libEGL Realpath() requirement).
#   3. Guarantees boot failsafes: debug.gles.layers="" & debug.vulkan.layers="" & persist.sys.afme.enable=0.
#      Per-app GLES loading happens exclusively in-process via afme_zygisk for armed games only.

MODDIR="${0%/*}"

RESETPROP="/data/adb/ksu/bin/resetprop"
[ -x "$RESETPROP" ] || RESETPROP="$(command -v resetprop 2>/dev/null)"

# ─── 1. Vulkan Native Layer (Implicit OEM Layer, kernel_umount-proof) ───────
if [ -f "$MODDIR/afme_vulkan/vulkan/libVkLayer_AFME.so" ] && [ ! -f /product/lib64/vulkan/libVkLayer_AFME.so ]; then
  chcon -R u:object_r:system_lib_file:s0 "$MODDIR/afme_vulkan" 2>/dev/null
  mount -t overlay -o ro,lowerdir="$MODDIR/afme_vulkan:/product/lib64" overlay /product/lib64 2>/dev/null
fi

# Defensive guard against KernelSU / SukiSU umount list hiding /product/lib64 from games
[ -x /data/adb/ksud ] && /data/adb/ksud umount remove /product/lib64 2>/dev/null

# Register Vulkan OEM layer ONLY when visibly mounted (crash-proof guard)
if [ -f /product/lib64/vulkan/libVkLayer_AFME.so ] && [ -n "$RESETPROP" ]; then
  CUR="$("$RESETPROP" ro.vulkan.layers.oem 2>/dev/null)"
  case ":$CUR:" in
    *:libVkLayer_AFME.so:*) ;;
    ::) "$RESETPROP" ro.vulkan.layers.oem "libVkLayer_AFME.so" ;;
    *)  "$RESETPROP" ro.vulkan.layers.oem "${CUR}:libVkLayer_AFME.so" ;;
  esac
fi

# ─── 2. OpenGL ES Native Layer (Real file in /data/local/debug/gles) ────────
mkdir -p /data/local/debug/gles /data/misc/framefx/armed /data/misc/framefx/luts 2>/dev/null
chmod 0755 /data/local/debug /data/local/debug/gles /data/misc/framefx /data/misc/framefx/armed /data/misc/framefx/luts 2>/dev/null
rm -f /data/misc/framefx/armed/* 2>/dev/null

if [ -f "$MODDIR/afme_gles/libAFME_layer.so" ]; then
  cp -f "$MODDIR/afme_gles/libAFME_layer.so" /data/local/debug/gles/libAFME_layer.so 2>/dev/null
  chmod 0644 /data/local/debug/gles/libAFME_layer.so 2>/dev/null
  chcon u:object_r:system_lib_file:s0 /data/local/debug/gles/libAFME_layer.so 2>/dev/null
fi

# ─── 3. Boot Failsafes (always start disarmed: 0 ns passthrough) ────────────
# CRITICAL: debug.gles.layers MUST remain empty at boot so zygote64's
# ZygoteInit.preloadOpenGL() never latches LayerLoader::mInitialized = true.
if [ -n "$RESETPROP" ]; then
  "$RESETPROP" debug.vulkan.layers ""
  "$RESETPROP" debug.gles.layers ""
  "$RESETPROP" persist.sys.afme.enable "0"
  "$RESETPROP" persist.sys.afme.app ""
  "$RESETPROP" persist.sys.afme.filter "0"
  "$RESETPROP" persist.sys.afme.filter.live "0"
  "$RESETPROP" persist.sys.afme.lut "0"
  "$RESETPROP" persist.sys.afme.hud_clean "0"
  "$RESETPROP" persist.sys.afme.depth_fx "0"
else
  setprop debug.vulkan.layers "" 2>/dev/null
  setprop debug.gles.layers "" 2>/dev/null
  setprop persist.sys.afme.enable "0" 2>/dev/null
  setprop persist.sys.afme.app "" 2>/dev/null
  setprop persist.sys.afme.filter "0" 2>/dev/null
  setprop persist.sys.afme.filter.live "0" 2>/dev/null
  setprop persist.sys.afme.lut "0" 2>/dev/null
  setprop persist.sys.afme.hud_clean "0" 2>/dev/null
  setprop persist.sys.afme.depth_fx "0" 2>/dev/null
fi

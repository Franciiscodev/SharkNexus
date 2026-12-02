#!/system/bin/sh
# Shark Space Port (HyperOS) — Late-start boot service
# 1. Failsafe imediato de carregamento (Bypass Charging nunca pode travar apos reboot).
# 2. Garante permissoes especiais (overlay, usage stats, notification listener, project media, whitelist).
# 3. Inicia o daemon root seguro shark_rootd.sh (Bypass Charging + Game Mode CPU/GPU).

MODDIR="${0%/*}"

# [SHARK-PATCH] Failsafe incondicional de boot: restaura carregamento normal e matriz de cor antes de qualquer servico
[ -w /sys/class/power_supply/battery/bypass_charging ] && echo 0 > /sys/class/power_supply/battery/bypass_charging 2>/dev/null
[ -w /sys/class/power_supply/battery/battery_charging_enabled ] && echo 1 > /sys/class/power_supply/battery/battery_charging_enabled 2>/dev/null
[ -w /sys/class/power_supply/battery/charging_enabled ] && echo 1 > /sys/class/power_supply/battery/charging_enabled 2>/dev/null
[ -w /sys/class/power_supply/battery/charge_disable ] && echo 0 > /sys/class/power_supply/battery/charge_disable 2>/dev/null
[ -w /sys/class/qcom-battery/charge_disable ] && echo 0 > /sys/class/qcom-battery/charge_disable 2>/dev/null
[ -w /sys/class/qcom-battery/charge_control_en ] && echo 0 > /sys/class/qcom-battery/charge_control_en 2>/dev/null
[ -w /sys/class/power_supply/battery/input_suspend ] && echo 0 > /sys/class/power_supply/battery/input_suspend 2>/dev/null
[ -w /sys/class/qcom-battery/input_suspend ] && echo 0 > /sys/class/qcom-battery/input_suspend 2>/dev/null
service call SurfaceFlinger 1015 i32 0 >/dev/null 2>&1
settings put secure accessibility_display_inversion_enabled 0 >/dev/null 2>&1
# [SHARK-PATCH] v2.0-phase9a: Failsafe de boot para Wireless ADB (#09) e HyperOS Edge-Gesture Lock (#07)
setprop service.adb.tcp.port -1 2>/dev/null
settings put secure gb_boosting 0 >/dev/null 2>&1
# [SHARK-PATCH] v2.3-nexus (Fase 15): Belt-and-suspenders AFME Graphics Engine boot failsafe (always start disarmed)
[ -x /data/adb/ksud ] && /data/adb/ksud umount remove /product/lib64 2>/dev/null
rm -f /data/misc/framefx/armed/* 2>/dev/null
RESETPROP="/data/adb/ksu/bin/resetprop"
[ -x "$RESETPROP" ] || RESETPROP="$(command -v resetprop 2>/dev/null)"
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
if [ -f "$MODDIR/afme_gles/libAFME_layer.so" ] && [ ! -f /data/local/debug/gles/libAFME_layer.so ]; then
  mkdir -p /data/local/debug/gles /data/misc/framefx/armed 2>/dev/null
  chmod 0755 /data/local/debug /data/local/debug/gles /data/misc/framefx /data/misc/framefx/armed 2>/dev/null
  cp -f "$MODDIR/afme_gles/libAFME_layer.so" /data/local/debug/gles/libAFME_layer.so 2>/dev/null
  chmod 0644 /data/local/debug/gles/libAFME_layer.so 2>/dev/null
  chcon u:object_r:system_lib_file:s0 /data/local/debug/gles/libAFME_layer.so 2>/dev/null
fi

while [ "$(getprop sys.boot_completed)" != "1" ]; do
  sleep 2
done
sleep 5

# [SHARK-PATCH] v2.0-phase9b: Failsafe obrigatorio de boot para Dynamic Downscaler / iPad View (#01/#02)
wm size reset >/dev/null 2>&1
wm density reset >/dev/null 2>&1

for pkg in \
  com.blackshark.gamelauncher \
  com.blackshark.gamedock \
  com.blackshark.gamesupport \
  com.blackshark.barrage \
  com.blackshark.sharkman \
  com.blackshark.discovery \
  com.blackshark.bsperipheral \
  com.blackshark.performancemaster \
  com.blackshark.stream; do
  if pm path "$pkg" >/dev/null 2>&1; then
    appops set "$pkg" SYSTEM_ALERT_WINDOW allow 2>/dev/null
    appops set --uid "$pkg" SYSTEM_ALERT_WINDOW allow 2>/dev/null
    appops set "$pkg" 10008 allow 2>/dev/null
    appops set "$pkg" 10021 allow 2>/dev/null
    # [SHARK-PATCH] v1.7-hyperos4: Protecao contra HyperOS 4 GreezeManager / App Standby freezer
    appops set "$pkg" RUN_IN_BACKGROUND allow 2>/dev/null
    appops set "$pkg" RUN_ANY_IN_BACKGROUND allow 2>/dev/null
    am set-standby-bucket "$pkg" active >/dev/null 2>&1
    cmd deviceidle whitelist "+$pkg" >/dev/null 2>&1
  fi
done

if pm path com.blackshark.gamelauncher >/dev/null 2>&1; then
  pm grant com.blackshark.gamelauncher android.permission.ACCESS_FINE_LOCATION 2>/dev/null
  pm grant com.blackshark.gamelauncher android.permission.ACCESS_COARSE_LOCATION 2>/dev/null
fi

if pm path com.blackshark.gamedock >/dev/null 2>&1; then
  appops set com.blackshark.gamedock GET_USAGE_STATS allow 2>/dev/null
  pm grant com.blackshark.gamedock android.permission.WRITE_SETTINGS 2>/dev/null
  pm grant com.blackshark.gamedock android.permission.WRITE_SECURE_SETTINGS 2>/dev/null
  am startservice -n com.blackshark.gamedock/com.blackshark.gamedock.GameDockService >/dev/null 2>&1
fi

if pm path com.blackshark.barrage >/dev/null 2>&1; then
  pm grant com.blackshark.barrage android.permission.WRITE_SECURE_SETTINGS 2>/dev/null
  cmd notification allow_listener com.blackshark.barrage/com.blackshark.barrage.service.NotificationMonitorService >/dev/null 2>&1
fi

if pm path com.blackshark.sharkman >/dev/null 2>&1; then
  pm grant com.blackshark.sharkman android.permission.READ_EXTERNAL_STORAGE 2>/dev/null
  pm grant com.blackshark.sharkman android.permission.WRITE_EXTERNAL_STORAGE 2>/dev/null
  appops set com.blackshark.sharkman READ_MEDIA_IMAGES allow 2>/dev/null
  appops set com.blackshark.sharkman READ_MEDIA_VIDEO allow 2>/dev/null
  appops set com.blackshark.sharkman MANAGE_EXTERNAL_STORAGE allow 2>/dev/null
fi

if pm path com.blackshark.gamesupport >/dev/null 2>&1; then
  # [SHARK-PATCH] v1.8-companion: Auto-grant MediaProjection for Scout Mode (Tactical Magnifier)
  appops set com.blackshark.gamesupport PROJECT_MEDIA allow 2>/dev/null
fi

if pm path com.blackshark.discovery >/dev/null 2>&1; then
  pm grant com.blackshark.discovery android.permission.READ_EXTERNAL_STORAGE 2>/dev/null
  pm grant com.blackshark.discovery android.permission.WRITE_EXTERNAL_STORAGE 2>/dev/null
  pm grant com.blackshark.discovery android.permission.RECORD_AUDIO 2>/dev/null
  appops set com.blackshark.discovery MANAGE_EXTERNAL_STORAGE allow 2>/dev/null
  appops set com.blackshark.discovery PROJECT_MEDIA allow 2>/dev/null
fi

if pm path com.blackshark.bsperipheral >/dev/null 2>&1; then
  pm grant com.blackshark.bsperipheral android.permission.ACCESS_FINE_LOCATION 2>/dev/null
  pm grant com.blackshark.bsperipheral android.permission.ACCESS_COARSE_LOCATION 2>/dev/null
  pm grant com.blackshark.bsperipheral android.permission.BLUETOOTH_SCAN 2>/dev/null
  pm grant com.blackshark.bsperipheral android.permission.BLUETOOTH_CONNECT 2>/dev/null
  pm grant com.blackshark.bsperipheral android.permission.BLUETOOTH_ADVERTISE 2>/dev/null
  pm grant com.blackshark.bsperipheral android.permission.READ_PHONE_STATE 2>/dev/null
  pm grant com.blackshark.bsperipheral android.permission.RECORD_AUDIO 2>/dev/null
  pm grant com.blackshark.bsperipheral android.permission.WRITE_EXTERNAL_STORAGE 2>/dev/null
fi

if pm path com.blackshark.performancemaster >/dev/null 2>&1; then
  appops set com.blackshark.performancemaster GET_USAGE_STATS allow 2>/dev/null
  pm grant com.blackshark.performancemaster android.permission.READ_PHONE_STATE 2>/dev/null
  pm grant com.blackshark.performancemaster android.permission.ACCESS_FINE_LOCATION 2>/dev/null
  pm grant com.blackshark.performancemaster android.permission.ACCESS_COARSE_LOCATION 2>/dev/null
  pm grant com.blackshark.performancemaster android.permission.ACCESS_BACKGROUND_LOCATION 2>/dev/null
fi

if pm path com.blackshark.stream >/dev/null 2>&1; then
  # [SHARK-PATCH] v2.0-phase10 (Onda 3): Zero-popup MediaProjection + internal audio for BlackSharkStream add-on
  appops set com.blackshark.stream PROJECT_MEDIA allow 2>/dev/null
  pm grant com.blackshark.stream android.permission.RECORD_AUDIO 2>/dev/null
  pm grant com.blackshark.stream android.permission.POST_NOTIFICATIONS 2>/dev/null
fi

# [SHARK-PATCH] Inicia daemon root hardware (Bypass Charging + Game Mode CPU/GPU + Display/Touch/Network/CleanRAM v1.9)
if [ -f "$MODDIR/shark_touch_helper.dex" ]; then
  chmod 0644 "$MODDIR/shark_touch_helper.dex" 2>/dev/null
fi
if [ -f "$MODDIR/shark_rootd.sh" ]; then
  chmod 0755 "$MODDIR/shark_rootd.sh" 2>/dev/null
  nohup /system/bin/sh "$MODDIR/shark_rootd.sh" >/dev/null 2>&1 &
fi

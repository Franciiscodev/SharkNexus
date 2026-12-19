#!/system/bin/sh
# [SHARK-PATCH] Shark Nexus (HyperOS) — Root Hardware Daemon (v2.3.0 / Fase 16C)
# Executa como uid=0 via service.sh (Magisk/KernelSU/SukiSU), sem exigir prompt su para apps.
# Recursos:
#   1. Bypass Charging seguro Multi-PMIC (incl. Qualcomm Glink qcom-battery/charge_control_en) com 5 camadas de failsafe.
#   2. Game Mode (Eco / Balanced / SolarCore / Ludicrous) Multi-SoC (Qualcomm Adreno + MediaTek/Devfreq).
#   3. Controle real de taxa de atualizacao (60 / 90 / 120 / 144 Hz / AUTO) com restauracao de fabrica.
#   4. Hunt Mode + Color Enhancement (HyperOS PQ 31106 + HWC 4x4 matrix 1015) + GPU Control Panel + Game Downscale.
#   5. Touch HAL root fallback + failsafe (miui.util.ITouchFeature via shark_touch_helper.dex) + CleanRAM (HyperOS 4).
#   6. Telemetria eletrica/termica (mA / C / V) + per-cluster CPU/GPU clocks + live FPS/GPU/CPU load p/ Android 14-17.
#   7. Espelho persistente de backup JSON em /data/adb/sharkspace_backup.json e IPC triplo (GameDock + GameLauncher + Stream).
#   8. v2.0 Onda 1: Wireless ADB (#09), Custom Root Scripts (#13) e HyperOS Edge-Gesture Lock (#07).
#   9. v2.5 Fase 16C: Shark Nexus Graphics Engine v0.8 (AFME Vulkan + GLES FG, Luwes Flow, Lapis HUD-Clean + Depth Buffer, Depth-Aware Kelir FX, SGSR 1 & 2 Temporal, 3D LUT .cube, AF, LOD Bias, 3D VRS, 17-Stage Live Filters c/ Splitscreen & AFME-STATS).
#  10. Nunca altera protecoes termicas do kernel (thermal_pwrlevel / thermal-engine).

APP_PKG="com.blackshark.gamedock"
APP_DIR="/data/user/0/${APP_PKG}"
IPC_DIR="${APP_DIR}/files"
CMD_FILE="${IPC_DIR}/shark_root_cmd"
STATE_FILE="${IPC_DIR}/shark_root_state"
STATE_TMP="${IPC_DIR}/shark_root_state.tmp"
PERF_PKG="com.blackshark.performancemaster"
PERF_DIR="/data/user/0/${PERF_PKG}"
PERF_IPC_DIR="${PERF_DIR}/files"
PERF_STATE_FILE="${PERF_IPC_DIR}/shark_root_state"
PERF_STATE_TMP="${PERF_IPC_DIR}/shark_root_state.tmp"
# [SHARK-PATCH] v2.0-phase9a: Dual-app IPC (state mirror + command intake) for GameLauncher (System Info + Pro Tools + Shark Stream)
LAUNCHER_PKG="com.blackshark.gamelauncher"
LAUNCHER_DIR="/data/user/0/${LAUNCHER_PKG}"
LAUNCHER_IPC_DIR="${LAUNCHER_DIR}/files"
LAUNCHER_CMD_FILE="${LAUNCHER_IPC_DIR}/shark_root_cmd"
LAUNCHER_STATE_FILE="${LAUNCHER_IPC_DIR}/shark_root_state"
LAUNCHER_STATE_TMP="${LAUNCHER_IPC_DIR}/shark_root_state.tmp"
# [SHARK-PATCH] v2.1-nexus: 3rd IPC channel for BlackSharkStream add-on (real Wireless ADB toggle inside PC Stream tab)
STREAM_PKG="com.blackshark.stream"
STREAM_DIR="/data/user/0/${STREAM_PKG}"
STREAM_IPC_DIR="${STREAM_DIR}/files"
STREAM_CMD_FILE="${STREAM_IPC_DIR}/shark_root_cmd"
STREAM_STATE_FILE="${STREAM_IPC_DIR}/shark_root_state"
STREAM_STATE_TMP="${STREAM_IPC_DIR}/shark_root_state.tmp"
APP_BACKUP_FILE="${IPC_DIR}/shark_port_backup.json"
ROOT_BACKUP_FILE="/data/adb/sharkspace_backup.json"
SHARK_SCRIPTS_DIR="/data/adb/shark_scripts"
SCRIPT_RESULT_FILE="/dev/shark_script_result"
PID_FILE="/dev/shark_rootd.pid"
DEFAULTS_FILE="/dev/shark_rootd_defaults"
# [SHARK-PATCH] v1.9-overhaul (Fase 8.4): Root-side Touch HAL helper DEX (ITouchFeature SELinux fallback & failsafe)
SCRIPT_DIR="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
TOUCH_HELPER_DEX="${SCRIPT_DIR}/shark_touch_helper.dex"
MODULE_VER="$(grep '^version=' "${SCRIPT_DIR}/module.prop" 2>/dev/null | head -n 1 | cut -d= -f2 | tr -d '\r\n')"
[ -z "$MODULE_VER" ] && MODULE_VER="v3.0-nexus"
MODULE_VER_CODE="$(grep '^versionCode=' "${SCRIPT_DIR}/module.prop" 2>/dev/null | head -n 1 | cut -d= -f2 | tr -d '\r\n')"
[ -z "$MODULE_VER_CODE" ] && MODULE_VER_CODE="33"
STREAM_LIVE_ACTIVE=0
MONITOR_OVERLAY_ACTIVE=0
[ -r "$TOUCH_HELPER_DEX" ] || TOUCH_HELPER_DEX="/data/adb/modules/sharkspace_hyperos_port/shark_touch_helper.dex"
LOG_TAG="SharkRootD"

if [ -f "$PID_FILE" ]; then
  OLD_PID="$(cat "$PID_FILE" 2>/dev/null)"
  if [ -n "$OLD_PID" ] && [ "$OLD_PID" != "$$" ] && [ -d "/proc/$OLD_PID" ]; then
    kill "$OLD_PID" 2>/dev/null
    sleep 1
  fi
fi
# [SHARK-PATCH] v1.8-companion: Guarantee strictly single shark_rootd.sh instance (fast ps+awk, never kills caller shell)
if command -v awk >/dev/null 2>&1; then
  for p in $(ps -ef 2>/dev/null | awk -v me="$$" -v pp="$PPID" '/\/shark_rootd\.sh$/ && $2 != me && $2 != pp {print $2}'); do
    kill "$p" 2>/dev/null
  done
fi
echo "$$" > "$PID_FILE"

log_i() {
  log -p i -t "$LOG_TAG" "$1" 2>/dev/null
}

log_w() {
  log -p w -t "$LOG_TAG" "$1" 2>/dev/null
}

# [SHARK-PATCH] v2.6-nexus: Modular POSIX sh loader (zero bashisms, deterministic order, fail-fast)
SHARK_LIB_DIR="${SCRIPT_DIR}/shark_rootd.d"
[ -d "$SHARK_LIB_DIR" ] || SHARK_LIB_DIR="/data/adb/modules/sharkspace_hyperos_port/shark_rootd.d"
for _shark_mod in \
  00_common.sh \
  10_bypass.sh \
  20_perf.sh \
  30_display.sh \
  35_hunt_color.sh \
  40_touch.sh \
  45_cleanram.sh \
  50_network.sh \
  55_adb_wifi.sh \
  60_scripts.sh \
  70_afme.sh \
  80_telemetry.sh \
  90_ipc_backup.sh; do
  if [ ! -r "${SHARK_LIB_DIR}/${_shark_mod}" ]; then
    log_w "FATAL: missing daemon module ${SHARK_LIB_DIR}/${_shark_mod}"
    exit 1
  fi
  . "${SHARK_LIB_DIR}/${_shark_mod}"
done
unset _shark_mod

# ==================== Inicializacao e Loop Watchdog ====================

# [SHARK-PATCH] v2.6-nexus: Flush final DAEMON_STOP state cleanly through shark_telemd (or shell fallback)
trap 'restore_all "DAEMON_STOP"; if is_telemd_alive; then stop_telemd; else publish_state_sh; fi; rm -f "$PID_FILE"; exit 0' INT TERM HUP

detect_rom_flavor
detect_bypass_node
detect_backlight_node
detect_gpu_node
detect_display_size
detect_afme_engine
capture_factory_defaults
force_charging_enabled
stop_corner_monitor

log_i "Started shark_rootd v2.6.0 (pid=$$, rom=${ROM_FLAVOR}, bypass=${BYPASS_NODE:-none}/${BYPASS_MODE:-none}, gpu=${GPU_VENDOR}:${GPU_DEVFREQ_DIR:-none}, disp=${PHYS_W}x${PHYS_H}@${PHYS_DPI}dpi, tablet=${PHYS_IS_TABLET}, afme=${AFME_INSTALLED}/vk=${AFME_VK_READY}/gl=${AFME_GL_READY})"

wait_tries=0
while [ ! -d "$APP_DIR" ] && [ "$wait_tries" -lt 60 ]; do
  sleep 2
  wait_tries=$((wait_tries + 1))
done
restore_backup_to_app
# [SHARK-PATCH] v2.6-nexus: Launch zero-fork C++ telemetry daemon (falls back to POSIX publish_state_sh if unavailable)
if ! start_telemd; then
  publish_state_sh
fi

SCREEN_OFF_TICKS=0
DEAD_DOCK_TICKS=0
STATE_REFRESH_TICKS=0
REVIVE_COOLDOWN_TICKS=0

while true; do
  did_cmd=0
  if process_command_file; then
    did_cmd=1
  fi
  if collect_script_result; then
    publish_state
    did_cmd=1
  fi
  if collect_clean_ram_result; then
    publish_state
    did_cmd=1
  fi
  if poll_corner_monitor; then
    publish_state
    did_cmd=1
  fi
  if [ "$REVIVE_COOLDOWN_TICKS" -gt 0 ]; then
    REVIVE_COOLDOWN_TICKS=$((REVIVE_COOLDOWN_TICKS - 1))
  fi

  # [SHARK-PATCH] v2.2-nexus: Auto-clear stream_live if BlackSharkStream process exited unexpectedly
  if [ "$STREAM_LIVE_ACTIVE" -eq 1 ] && ! pidof "$STREAM_PKG" >/dev/null 2>&1; then
    STREAM_LIVE_ACTIVE=0
    LAST_EVENT="STREAM_LIVE_AUTO_CLEAR"
    publish_state
  fi

  # [SHARK-PATCH] v2.0-phase9a: Wireless ADB (#09) security watchdog (Wi-Fi drop / 5-min timer / screen-off)
  if [ "$ADB_WIFI_ACTIVE" -eq 1 ]; then
    cur_wifi_ip="$(detect_wlan_ip)"
    if [ -z "$cur_wifi_ip" ]; then
      apply_adb_wifi_off "ADB_WIFI_AUTO_NO_WIFI"
      publish_state
    else
      ADB_WIFI_IP="$cur_wifi_ip"
      if [ "$ADB_WIFI_POLICY" = "5MIN" ] && [ "$ADB_WIFI_EXPIRE_TS" -gt 0 ]; then
        now_adb="$(date +%s 2>/dev/null || echo 0)"
        if [ "$now_adb" -ge "$ADB_WIFI_EXPIRE_TS" ] 2>/dev/null; then
          apply_adb_wifi_off "ADB_WIFI_AUTO_5MIN"
          publish_state
        fi
      elif [ "$ADB_WIFI_POLICY" = "SCREEN_OFF" ]; then
        if ! is_screen_on; then
          ADB_WIFI_SCREEN_OFF_TICKS=$((ADB_WIFI_SCREEN_OFF_TICKS + 1))
          if [ "$ADB_WIFI_SCREEN_OFF_TICKS" -ge 10 ]; then
            apply_adb_wifi_off "ADB_WIFI_AUTO_SCREEN_OFF"
            publish_state
          fi
        else
          ADB_WIFI_SCREEN_OFF_TICKS=0
        fi
      fi
    fi
  fi

  if [ "$BYPASS_ACTIVE" -eq 1 ] || [ "$BYPASS_PAUSED_FOR_FLOOR" -eq 1 ] || [ "$CURRENT_PROFILE" != "BALANCED" ] || [ "$CURRENT_REFRESH" != "AUTO" ] || [ "$HUNT_ACTIVE" != "OFF" ] || [ "$COLOR_MODE" != "OFF" ] || [ "$GPU_TUNER_MODE" != "STANDARD" ] || [ "$TOUCH_GAME_ACTIVE" -eq 1 ] || [ "$EDGE_GUARD_ACTIVE" -eq 1 ] || [ "$DISP_WM_OVERRIDDEN" -eq 1 ] || [ "$NET_LOW_LATENCY_ACTIVE" -eq 1 ] || [ "$NET_GAME_PRIO_ACTIVE" -eq 1 ] || [ "$NET_BG_LIMIT_ACTIVE" -eq 1 ] || [ "$AFME_GPU_FLOOR_ACTIVE" -eq 1 ] || { [ "$BYPASS_GAME_ACTIVE" -eq 1 ] && [ "$BYPASS_THERMAL_C" -gt 0 ]; }; then
    if [ "$CURRENT_PROFILE" != "BALANCED" ] || [ "$GPU_TUNER_MODE" != "STANDARD" ] || [ "$AFME_GPU_FLOOR_ACTIVE" -eq 1 ]; then
      enforce_active_profile
    fi
    if [ "$BYPASS_ACTIVE" -eq 1 ] && ! is_charger_online; then
      disable_bypass_charging "AUTO_OFF_UNPLUGGED"
      publish_state
    fi

    if [ "$BYPASS_ACTIVE" -eq 1 ]; then
      cap="$(get_battery_capacity)"
      eff_floor=15
      if [ "$BYPASS_FLOOR_PCT" -gt 0 ] 2>/dev/null; then
        eff_floor="$BYPASS_FLOOR_PCT"
      fi
      if [ "$cap" -lt "$eff_floor" ]; then
        if [ "$BYPASS_FLOOR_PCT" -gt 0 ] 2>/dev/null; then
          force_charging_enabled
          BYPASS_PAUSED_FOR_FLOOR=1
          LAST_ERR="NONE"
          LAST_EVENT="BYPASS_PAUSED_FLOOR_${cap}"
          log_i "Bypass paused for Battery Floor (${cap}% < ${BYPASS_FLOOR_PCT}%), recharging to $((BYPASS_FLOOR_PCT + 5))%"
          publish_state
        else
          disable_bypass_charging "AUTO_OFF_LOW_BAT"
          publish_state
        fi
      fi
    elif [ "$BYPASS_PAUSED_FOR_FLOOR" -eq 1 ]; then
      if ! is_charger_online; then
        BYPASS_PAUSED_FOR_FLOOR=0
        publish_state
      else
        cap="$(get_battery_capacity)"
        resume_target=$((BYPASS_FLOOR_PCT + 5))
        if [ "$cap" -ge "$resume_target" ] 2>/dev/null; then
          if enable_bypass_charging; then
            LAST_EVENT="BYPASS_RESUMED_FLOOR"
            log_i "Bypass resumed after floor recharge (${cap}% >= ${resume_target}%)"
          fi
          publish_state
        fi
      fi
    elif [ "$BYPASS_GAME_ACTIVE" -eq 1 ] && [ "$BYPASS_THERMAL_C" -gt 0 ] && is_charger_online; then
      t_now="$(get_battery_temp_c)"
      t_int="${t_now%%.*}"
      case "$t_int" in
        ''|*[!0-9]*) t_int=0 ;;
      esac
      if [ "$t_int" -ge "$BYPASS_THERMAL_C" ] 2>/dev/null; then
        if enable_bypass_charging; then
          BYPASS_AUTO_THERMAL_ON=1
          LAST_EVENT="AUTO_ON_THERMAL_${t_int}C"
          log_i "Thermal Auto-Bypass ENABLED (${t_now}C >= ${BYPASS_THERMAL_C}C)"
          publish_state
        fi
      fi
    fi

    if ! is_screen_on; then
      SCREEN_OFF_TICKS=$((SCREEN_OFF_TICKS + 1))
      if [ "$SCREEN_OFF_TICKS" -ge 30 ]; then
        restore_all "AUTO_OFF_SCREEN_OFF"
        publish_state
        SCREEN_OFF_TICKS=0
      fi
    else
      SCREEN_OFF_TICKS=0
    fi

    if ! pidof "$APP_PKG" >/dev/null 2>&1; then
      DEAD_DOCK_TICKS=$((DEAD_DOCK_TICKS + 1))
      if [ "$DEAD_DOCK_TICKS" -ge 6 ]; then
        restore_all "AUTO_OFF_DOCK_DEAD"
        publish_state
        DEAD_DOCK_TICKS=0
      fi
    else
      DEAD_DOCK_TICKS=0
    fi

    STATE_REFRESH_TICKS=$((STATE_REFRESH_TICKS + 1))
    if [ "$STATE_REFRESH_TICKS" -ge 4 ]; then
      # [SHARK-PATCH] v2.6-nexus: When shark_telemd is alive it publishes autonomously (0 forks in shark_rootd)
      if is_telemd_alive; then
        sync_bypass_active_fast
      else
        maybe_respawn_telemd
        publish_state
      fi
      STATE_REFRESH_TICKS=0
    fi
    sleep 0.5
  else
    SCREEN_OFF_TICKS=0
    DEAD_DOCK_TICKS=0
    STATE_REFRESH_TICKS=$((STATE_REFRESH_TICKS + 1))
    refresh_limit=10
    if ! is_telemd_alive; then
      if [ "$MONITOR_OVERLAY_ACTIVE" -eq 1 ] || pidof "$PERF_PKG" >/dev/null 2>&1 || pidof "$LAUNCHER_PKG" >/dev/null 2>&1 || { [ "$AFME_ARMED" -eq 1 ] && [ "$BYPASS_GAME_ACTIVE" -eq 1 ]; }; then
        refresh_limit=1
      fi
    fi
    if [ "$STATE_REFRESH_TICKS" -ge "$refresh_limit" ]; then
      if ! is_telemd_alive; then
        maybe_respawn_telemd
        publish_state
      fi
      # [SHARK-PATCH] v1.5.1-core: Auto-revive GameDockService if HyperOS MiuiMemoryService reaped it while screen is on
      if is_screen_on && [ "$REVIVE_COOLDOWN_TICKS" -eq 0 ] && ! pidof "$APP_PKG" >/dev/null 2>&1; then
        if [ -d "$APP_DIR" ]; then
          am startservice -n "${APP_PKG}/${APP_PKG}.GameDockService" >/dev/null 2>&1
          log_i "Auto-revived GameDockService after system reclaim"
          REVIVE_COOLDOWN_TICKS=30
        fi
      fi
      STATE_REFRESH_TICKS=0
    fi
    if [ "$did_cmd" -eq 1 ]; then
      sleep 0.5
    elif is_screen_on; then
      sleep 0.5
    else
      sleep 2
    fi
  fi
done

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
[ -z "$MODULE_VER" ] && MODULE_VER="v2.5-nexus"
STREAM_LIVE_ACTIVE=0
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

# ==================== Descoberta Multi-PMIC e Multi-SoC ====================

BYPASS_NODE=""
BYPASS_MODE=""
# BYPASS_MODE:
#   enable_node      -> 1=charging, 0=bypass
#   suspend_node     -> 0=charging, 1=bypass (charge_disable / qcom-battery charge_control_en)
#   suspend_fallback -> 0=charging, 1=input_suspend

detect_bypass_node() {
  if [ -w "/sys/class/power_supply/battery/bypass_charging" ]; then
    # [SHARK-PATCH] v1.8.2: True 0 mA hardware bypass node (Ki-kernel / custom HyperOS kernels on SM8250+)
    BYPASS_NODE="/sys/class/power_supply/battery/bypass_charging"
    BYPASS_MODE="suspend_node"
  elif [ -w "/sys/class/power_supply/battery/battery_charging_enabled" ]; then
    BYPASS_NODE="/sys/class/power_supply/battery/battery_charging_enabled"
    BYPASS_MODE="enable_node"
  elif [ -w "/sys/class/power_supply/battery/charging_enabled" ]; then
    BYPASS_NODE="/sys/class/power_supply/battery/charging_enabled"
    BYPASS_MODE="enable_node"
  elif [ -w "/sys/class/qcom-battery/charge_disable" ]; then
    BYPASS_NODE="/sys/class/qcom-battery/charge_disable"
    BYPASS_MODE="suspend_node"
  elif [ -w "/sys/class/power_supply/battery/charge_disable" ]; then
    BYPASS_NODE="/sys/class/power_supply/battery/charge_disable"
    BYPASS_MODE="suspend_node"
  elif [ -w "/sys/class/qcom-battery/charge_control_en" ]; then
    # [SHARK-PATCH] v1.7-hyperos4: Qualcomm PMIC Glink (SM8635/SM8650/SM8750 HyperOS 2-4) — keeps VBUS online while halting battery charging
    BYPASS_NODE="/sys/class/qcom-battery/charge_control_en"
    BYPASS_MODE="suspend_node"
  elif [ -w "/sys/class/power_supply/battery/input_suspend" ]; then
    BYPASS_NODE="/sys/class/power_supply/battery/input_suspend"
    BYPASS_MODE="suspend_fallback"
  elif [ -w "/sys/class/qcom-battery/input_suspend" ]; then
    BYPASS_NODE="/sys/class/qcom-battery/input_suspend"
    BYPASS_MODE="suspend_fallback"
  fi
}

BACKLIGHT_NODE=""
detect_backlight_node() {
  for p in /sys/class/backlight/*/brightness /sys/class/leds/lcd-backlight/brightness; do
    if [ -r "$p" ]; then
      BACKLIGHT_NODE="$p"
      break
    fi
  done
}

GPU_DEVFREQ_DIR=""
GPU_VENDOR="none"
detect_gpu_node() {
  if [ -d "/sys/class/kgsl/kgsl-3d0/devfreq" ] && [ -r "/sys/class/kgsl/kgsl-3d0/devfreq/available_frequencies" ]; then
    GPU_DEVFREQ_DIR="/sys/class/kgsl/kgsl-3d0/devfreq"
    GPU_VENDOR="adreno"
    return
  fi
  for d in /sys/class/devfreq/*mali* /sys/class/devfreq/*gpu* /sys/class/devfreq/*g3d*; do
    if [ -d "$d" ] && [ -r "$d/available_frequencies" ] && [ -w "$d/min_freq" ]; then
      GPU_DEVFREQ_DIR="$d"
      GPU_VENDOR="mali_devfreq"
      return
    fi
  done
  if [ -d "/proc/gpufreqv2" ]; then
    GPU_VENDOR="mtk_gpufreqv2"
  fi
}

sort_freqs_asc() {
  printf '%s\n' $1 | grep -E '^[0-9]+$' | sort -n -u | tr '\n' ' '
}

pick_freq_pct() {
  list="$1"
  pct="$2"
  set -- $list
  cnt=$#
  if [ "$cnt" -le 0 ]; then
    echo ""
    return
  fi
  idx=$(( (cnt - 1) * pct / 100 ))
  [ "$idx" -lt 0 ] && idx=0
  [ "$idx" -ge "$cnt" ] && idx=$((cnt - 1))
  i=0
  for val in "$@"; do
    if [ "$i" -eq "$idx" ]; then
      echo "$val"
      return
    fi
    i=$((i + 1))
  done
  echo "$1"
}

DISP_W=""
DISP_H=""
PHYS_W=""
PHYS_H=""
PHYS_DPI=""
PHYS_IS_TABLET=0
DISP_MODE="NATIVE"
DISP_SCALE="1.0"
DISP_CUR_W=""
DISP_CUR_H=""
DISP_CUR_DPI=""
DISP_WM_OVERRIDDEN=0
DISP_APP_PKG=""

detect_display_size() {
  # [SHARK-PATCH] v2.0-phase9b: Capture strictly Physical size & Physical density (never Override) for Unified Display Controller
  phys_sz="$(wm size 2>/dev/null | awk '/Physical size:/{print $3; exit}')"
  if [ -z "$phys_sz" ]; then
    phys_sz="$(wm size 2>/dev/null | grep -oE '[0-9]+x[0-9]+' | head -n 1)"
  fi
  if [ -n "$phys_sz" ]; then
    PHYS_W="$(echo "$phys_sz" | cut -dx -f1)"
    PHYS_H="$(echo "$phys_sz" | cut -dx -f2)"
    DISP_W="$PHYS_W"
    DISP_H="$PHYS_H"
    DISP_CUR_W="$PHYS_W"
    DISP_CUR_H="$PHYS_H"
  fi
  phys_d="$(wm density 2>/dev/null | awk '/Physical density:/{print $3; exit}')"
  if [ -z "$phys_d" ]; then
    phys_d="$(wm density 2>/dev/null | grep -oE '[0-9]+' | head -n 1)"
  fi
  case "$phys_d" in
    ''|*[!0-9]*) phys_d=440 ;;
  esac
  PHYS_DPI="$phys_d"
  DISP_CUR_DPI="$phys_d"
  PHYS_IS_TABLET=0
  if [ -n "$PHYS_W" ] && [ -n "$PHYS_H" ] && [ "$PHYS_W" -gt 0 ] && [ "$PHYS_H" -gt 0 ] 2>/dev/null; then
    if [ "$PHYS_W" -le "$PHYS_H" ]; then
      p_short="$PHYS_W"
      p_long="$PHYS_H"
    else
      p_short="$PHYS_H"
      p_long="$PHYS_W"
    fi
    aspect_x100=$(( (p_long * 100) / p_short ))
    if [ "$aspect_x100" -le 155 ] 2>/dev/null; then
      PHYS_IS_TABLET=1
    fi
  fi
}

defaults_look_corrupt() {
  [ ! -f "$DEFAULTS_FILE" ] && return 0
  # Reject boot-boost defaults where stock_min == stock_max (e.g. 1804800:1804800) or missing HyperOS 4 secure user_refresh_rate
  if ! grep -q '^REFRESH_SEC_USER=' "$DEFAULTS_FILE" 2>/dev/null; then
    return 0
  fi
  for line in $(grep '^CPU_policy' "$DEFAULTS_FILE" 2>/dev/null); do
    vals="${line#*=}"
    cmin="$(echo "$vals" | cut -d: -f1)"
    cmax="$(echo "$vals" | cut -d: -f2)"
    if [ -n "$cmin" ] && [ -n "$cmax" ] && [ "$cmin" -eq "$cmax" ] 2>/dev/null; then
      return 0
    fi
  done
  return 1
}

capture_factory_defaults() {
  if ! defaults_look_corrupt; then
    return
  fi
  : > "$DEFAULTS_FILE"
  for pol in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -d "$pol" ] || continue
    pname="$(basename "$pol")"
    # [SHARK-PATCH] v1.8.2: Use hardware cpuinfo_min_freq/cpuinfo_max_freq (fallback: sorted available_frequencies)
    # so boot-boost locks on scaling_min_freq NEVER corrupt Eco/Balanced defaults!
    smin="$(cat "$pol/cpuinfo_min_freq" 2>/dev/null)"
    smax="$(cat "$pol/cpuinfo_max_freq" 2>/dev/null)"
    if [ -z "$smin" ] || [ -z "$smax" ] || [ "$smin" -ge "$smax" ] 2>/dev/null; then
      avail_s="$(sort_freqs_asc "$(cat "$pol/scaling_available_frequencies" 2>/dev/null)")"
      if [ -n "$avail_s" ]; then
        set -- $avail_s
        smin="$1"
        for fval in "$@"; do smax="$fval"; done
      fi
    fi
    [ -z "$smin" ] && smin="$(cat "$pol/scaling_min_freq" 2>/dev/null)"
    [ -z "$smax" ] && smax="$(cat "$pol/scaling_max_freq" 2>/dev/null)"
    sgov="$(cat "$pol/scaling_governor" 2>/dev/null)"
    [ -n "$smin" ] && [ -n "$smax" ] && echo "CPU_${pname}=${smin}:${smax}:${sgov}" >> "$DEFAULTS_FILE"
  done
  if [ -n "$GPU_DEVFREQ_DIR" ]; then
    gavail_s="$(sort_freqs_asc "$(cat "$GPU_DEVFREQ_DIR/available_frequencies" 2>/dev/null)")"
    gmin=""
    gmax=""
    if [ -n "$gavail_s" ]; then
      set -- $gavail_s
      gmin="$1"
      for fval in "$@"; do gmax="$fval"; done
    fi
    [ -z "$gmin" ] && gmin="$(cat "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null)"
    [ -z "$gmax" ] && gmax="$(cat "$GPU_DEVFREQ_DIR/max_freq" 2>/dev/null)"
    ggov="$(cat "$GPU_DEVFREQ_DIR/governor" 2>/dev/null)"
    [ -n "$gmin" ] && [ -n "$gmax" ] && echo "GPU=${gmin}:${gmax}:${ggov}" >> "$DEFAULTS_FILE"
  fi
  echo "REFRESH_MIUI=$(settings get secure miui_refresh_rate 2>/dev/null)" >> "$DEFAULTS_FILE"
  echo "REFRESH_SEC_USER=$(settings get secure user_refresh_rate 2>/dev/null)" >> "$DEFAULTS_FILE"
  echo "REFRESH_USER=$(settings get system user_refresh_rate 2>/dev/null)" >> "$DEFAULTS_FILE"
  echo "REFRESH_PEAK=$(settings get system peak_refresh_rate 2>/dev/null)" >> "$DEFAULTS_FILE"
  echo "REFRESH_MIN=$(settings get system min_refresh_rate 2>/dev/null)" >> "$DEFAULTS_FILE"
  chmod 0600 "$DEFAULTS_FILE" 2>/dev/null
}

get_default_line() {
  key="$1"
  grep "^${key}=" "$DEFAULTS_FILE" 2>/dev/null | head -n 1 | cut -d= -f2
}

# ==================== Operacoes de Hardware (Allowlist) ====================

BYPASS_ACTIVE=0
CURRENT_PROFILE="BALANCED"
CURRENT_REFRESH="AUTO"
HUNT_ACTIVE="OFF"
# [SHARK-PATCH] v1.9-overhaul (Fase 8.3): Display Color Enhancement, GPU Control Panel & Game Downscale state
COLOR_MODE="OFF"
COLOR_PKG=""
COLOR_MATRIX=""
GPU_TUNER_MODE="STANDARD"
GPU_TUNER_MIN=""
GPU_TUNER_MAX=""
# [SHARK-PATCH] v1.9-overhaul (Fase 8.4): Touch HAL game mode tracking for watchdog failsafe
TOUCH_GAME_ACTIVE=0
# [SHARK-PATCH] v1.9-overhaul (Fase 8.6): Network Low-Latency, TCP Game Priority & Background Traffic Limit state
NET_LOW_LATENCY_ACTIVE=0
NET_GAME_PRIO_ACTIVE=0
NET_BG_LIMIT_ACTIVE=0
NET_BG_PREV_RESTRICT=""
NET_BG_WHITELIST_UIDS=""
NET_BG_GAME_PKG=""
NET_STOCK_TCP_LOW_LAT=""
NET_STOCK_TCP_FASTOPEN=""
NET_STOCK_TCP_SLOW_START=""
# [SHARK-PATCH] v1.9-overhaul (Fase 8.7): Companion Bypass Floor/Thermal automation + Hunt Intensity
BYPASS_FLOOR_PCT=20
BYPASS_THERMAL_C=0
BYPASS_PAUSED_FOR_FLOOR=0
BYPASS_GAME_ACTIVE=0
BYPASS_AUTO_THERMAL_ON=0
HUNT_INTENSITY=100
HUNT_AUTO_EXIT=1
LAST_ERR="NONE"
LAST_EVENT="INIT"

is_charger_online() {
  for f in /sys/class/power_supply/usb/online /sys/class/power_supply/usb/present /sys/class/power_supply/ac/online /sys/class/power_supply/dc/online; do
    if [ -r "$f" ]; then
      v="$(cat "$f" 2>/dev/null)"
      if [ "$v" = "1" ]; then
        return 0
      fi
    fi
  done
  return 1
}

get_battery_capacity() {
  cap="$(cat /sys/class/power_supply/battery/capacity 2>/dev/null)"
  case "$cap" in
    ''|*[!0-9]*) echo "0" ;;
    *) echo "$cap" ;;
  esac
}

get_battery_current_ma() {
  raw="$(cat /sys/class/power_supply/battery/current_now 2>/dev/null)"
  case "$raw" in
    ''|*[!0-9-]*) echo "0" ;;
    *)
      # Qualcomm/Xiaomi reportam microamperes (uA); valores pequenos (<10000) ja estao em mA
      abs_v="${raw#-}"
      if [ "$abs_v" -ge 10000 ] 2>/dev/null; then
        echo "$((raw / 1000))"
      else
        echo "$raw"
      fi
      ;;
  esac
}

get_battery_temp_c() {
  raw="$(cat /sys/class/power_supply/battery/temp 2>/dev/null)"
  case "$raw" in
    ''|*[!0-9-]*) echo "0.0" ;;
    *)
      whole=$((raw / 10))
      frac=$((raw % 10))
      frac="${frac#-}"
      echo "${whole}.${frac}"
      ;;
  esac
}

read_live_fps() {
  for p in /sys/class/drm/sde-crtc-0/measured_fps /sys/devices/virtual/graphics/fb0/measured_fps /sys/class/graphics/fb0/measured_fps; do
    if [ -r "$p" ]; then
      line="$(cat "$p" 2>/dev/null)"
      val="$(echo "$line" | sed -n 's/.*fps:[[:space:]]*\([0-9][0-9]*\).*/\1/p')"
      [ -z "$val" ] && val="$(echo "$line" | grep -oE '^[0-9]+')"
      if [ -n "$val" ] && [ "$val" -gt 0 ] 2>/dev/null; then
        echo "$val"
        return
      fi
    fi
  done
  # [SHARK-PATCH] v1.7-hyperos4: Fallback to mi_display dynamic_fps on HyperOS 2-4 Qualcomm/Xiaomi panels when measured_fps is idle (0)
  if [ -r "/sys/devices/virtual/mi_display/disp_feature/disp-DSI-0/dynamic_fps" ]; then
    val="$(cat /sys/devices/virtual/mi_display/disp_feature/disp-DSI-0/dynamic_fps 2>/dev/null | grep -oE '^[0-9]+')"
    if [ -n "$val" ] && [ "$val" -gt 0 ] 2>/dev/null; then
      echo "$val"
      return
    fi
  fi
  echo "0"
}

read_live_gpu_busy() {
  if [ -r "/sys/class/kgsl/kgsl-3d0/gpu_busy_percentage" ]; then
    raw="$(cat /sys/class/kgsl/kgsl-3d0/gpu_busy_percentage 2>/dev/null | grep -oE '[0-9]+' | head -n 1)"
    echo "${raw:-0}"
    return
  fi
  if [ -n "$GPU_DEVFREQ_DIR" ] && [ -r "$GPU_DEVFREQ_DIR/load" ]; then
    raw="$(cat "$GPU_DEVFREQ_DIR/load" 2>/dev/null | grep -oE '[0-9]+' | head -n 1)"
    echo "${raw:-0}"
    return
  fi
  echo "-1"
}

PREV_CPU_TOTAL=0
PREV_CPU_IDLE=0
LIVE_CPU_LOAD="-1"

update_live_cpu_load() {
  if [ ! -r /proc/stat ]; then
    LIVE_CPU_LOAD="-1"
    return
  fi
  if command -v awk >/dev/null 2>&1; then
    res="$(awk -v pt="$PREV_CPU_TOTAL" -v pi="$PREV_CPU_IDLE" 'NR==1 {
      idle = $5 + $6;
      tot = $2 + $3 + $4 + idle + $7 + $8 + $9;
      pct = -1;
      if (pt > 0 && tot > pt) {
        dt = tot - pt;
        di = idle - pi;
        if (di < 0) di = 0;
        pct = int((dt - di) * 100 / dt);
        if (pct < 0) pct = 0;
        if (pct > 100) pct = 100;
      }
      printf "%d %.0f %.0f\n", pct, tot, idle;
      exit
    }' /proc/stat 2>/dev/null)"
    if [ -n "$res" ]; then
      read -r pct tot idle <<EOF
$res
EOF
      if [ -n "$tot" ] && [ -n "$idle" ]; then
        PREV_CPU_TOTAL="$tot"
        PREV_CPU_IDLE="$idle"
        [ "$pct" -ge 0 ] 2>/dev/null && LIVE_CPU_LOAD="$pct"
      fi
      return
    fi
  fi
  read -r _ u n s id io irq sirq st _ < /proc/stat 2>/dev/null
  case "$u" in
    ''|*[!0-9]*) LIVE_CPU_LOAD="-1"; return ;;
  esac
  idle_all=$(( ${id:-0} + ${io:-0} ))
  total=$(( ${u:-0} + ${n:-0} + ${s:-0} + idle_all + ${irq:-0} + ${sirq:-0} + ${st:-0} ))
  if [ "$PREV_CPU_TOTAL" -gt 0 ] && [ "$total" -gt "$PREV_CPU_TOTAL" ] 2>/dev/null; then
    dt=$(( total - PREV_CPU_TOTAL ))
    di=$(( idle_all - PREV_CPU_IDLE ))
    [ "$di" -lt 0 ] && di=0
    pct=$(( (dt - di) * 100 / dt ))
    [ "$pct" -lt 0 ] && pct=0
    [ "$pct" -gt 100 ] && pct=100
    LIVE_CPU_LOAD="$pct"
  fi
  PREV_CPU_TOTAL="$total"
  PREV_CPU_IDLE="$idle_all"
}

is_screen_on() {
  if [ -n "$BACKLIGHT_NODE" ] && [ -r "$BACKLIGHT_NODE" ]; then
    b="$(cat "$BACKLIGHT_NODE" 2>/dev/null)"
    case "$b" in
      ''|*[!0-9]*) return 0 ;;
      0) return 1 ;;
      *) return 0 ;;
    esac
  fi
  return 0
}

force_charging_enabled() {
  if [ -n "$BYPASS_NODE" ] && [ -w "$BYPASS_NODE" ]; then
    if [ "$BYPASS_MODE" = "enable_node" ]; then
      echo 1 > "$BYPASS_NODE" 2>/dev/null
    elif [ "$BYPASS_MODE" = "suspend_node" ] || [ "$BYPASS_MODE" = "suspend_fallback" ]; then
      echo 0 > "$BYPASS_NODE" 2>/dev/null
    fi
  fi
  BYPASS_ACTIVE=0
}

enable_bypass_charging() {
  if [ -z "$BYPASS_NODE" ] || [ ! -w "$BYPASS_NODE" ]; then
    LAST_ERR="UNSUPPORTED"
    BYPASS_ACTIVE=0
    return 1
  fi
  if ! is_charger_online; then
    LAST_ERR="NO_CHARGER"
    force_charging_enabled
    return 1
  fi
  cap="$(get_battery_capacity)"
  eff_floor=15
  if [ "$BYPASS_FLOOR_PCT" -gt 0 ] 2>/dev/null; then
    eff_floor="$BYPASS_FLOOR_PCT"
  fi
  if [ "$cap" -lt "$eff_floor" ]; then
    LAST_ERR="LOW_BATTERY"
    force_charging_enabled
    return 1
  fi
  BYPASS_PAUSED_FOR_FLOOR=0
  if [ "$BYPASS_MODE" = "enable_node" ]; then
    echo 0 > "$BYPASS_NODE" 2>/dev/null
    cur="$(cat "$BYPASS_NODE" 2>/dev/null)"
    if [ "$cur" = "0" ]; then
      BYPASS_ACTIVE=1
      LAST_ERR="NONE"
      LAST_EVENT="BYPASS_ON"
      log_i "Bypass Charging ENABLED (${BYPASS_NODE}=0, cap=${cap}%)"
      return 0
    fi
  elif [ "$BYPASS_MODE" = "suspend_node" ] || [ "$BYPASS_MODE" = "suspend_fallback" ]; then
    echo 1 > "$BYPASS_NODE" 2>/dev/null
    cur="$(cat "$BYPASS_NODE" 2>/dev/null)"
    if [ "$cur" = "1" ]; then
      BYPASS_ACTIVE=1
      LAST_ERR="NONE"
      LAST_EVENT="BYPASS_ON"
      log_i "Bypass Charging ENABLED (${BYPASS_NODE}=1, mode=${BYPASS_MODE}, cap=${cap}%)"
      return 0
    fi
  fi
  LAST_ERR="WRITE_FAILED"
  force_charging_enabled
  return 1
}

disable_bypass_charging() {
  reason="$1"
  force_charging_enabled
  BYPASS_PAUSED_FOR_FLOOR=0
  BYPASS_AUTO_THERMAL_ON=0
  LAST_ERR="NONE"
  LAST_EVENT="${reason:-BYPASS_OFF}"
  log_i "Bypass Charging DISABLED (reason=${LAST_EVENT})"
}

# [SHARK-PATCH] v1.9-overhaul (Fase 8.7): Companion Bypass Floor & Thermal Auto-Bypass setters
apply_bypass_floor() {
  pct="$1"
  case "$pct" in
    0|20|30|40|50)
      BYPASS_FLOOR_PCT="$pct"
      if [ "$pct" -eq 0 ]; then
        BYPASS_PAUSED_FOR_FLOOR=0
      fi
      LAST_ERR="NONE"
      LAST_EVENT="BYPASS_FLOOR_${pct}"
      log_i "Bypass Minimum Battery Floor set to ${pct}%"
      ;;
    *)
      LAST_ERR="INVALID_BYPASS_FLOOR"
      log_w "Rejected invalid BYPASS_FLOOR: $pct"
      return 1
      ;;
  esac
}

apply_bypass_thermal() {
  deg="$1"
  case "$deg" in
    0|40|42|45)
      BYPASS_THERMAL_C="$deg"
      LAST_ERR="NONE"
      LAST_EVENT="BYPASS_THERMAL_${deg}"
      log_i "Bypass Thermal Auto-Enable set to ${deg}C"
      ;;
    *)
      LAST_ERR="INVALID_BYPASS_THERMAL"
      log_w "Rejected invalid BYPASS_THERMAL: $deg"
      return 1
      ;;
  esac
}

apply_hunt_auto_exit() {
  flag="$1"
  case "$flag" in
    0|1)
      HUNT_AUTO_EXIT="$flag"
      LAST_ERR="NONE"
      LAST_EVENT="HUNT_AUTO_EXIT_${flag}"
      log_i "Hunt Mode Auto-Disable on Exit set to ${flag}"
      ;;
    *)
      LAST_ERR="INVALID_HUNT_FLAG"
      log_w "Rejected invalid HUNT_AUTO_EXIT: $flag"
      return 1
      ;;
  esac
}

write_cpu_policy_limits() {
  pol="$1"
  target_min="$2"
  target_max="$3"
  stock_min="$4"
  stock_max="$5"
  [ -w "$pol/scaling_min_freq" ] || return
  [ -w "$pol/scaling_max_freq" ] || return
  [ -z "$target_min" ] && target_min="$stock_min"
  [ -z "$target_max" ] && target_max="$stock_max"
  [ "$target_min" -gt "$target_max" ] && target_min="$target_max"

  echo "$stock_min" > "$pol/scaling_min_freq" 2>/dev/null
  echo "$stock_max" > "$pol/scaling_max_freq" 2>/dev/null
  echo "$target_max" > "$pol/scaling_max_freq" 2>/dev/null
  echo "$target_min" > "$pol/scaling_min_freq" 2>/dev/null
}

write_gpu_limits() {
  [ -z "$GPU_DEVFREQ_DIR" ] && return
  [ -w "$GPU_DEVFREQ_DIR/min_freq" ] || return
  [ -w "$GPU_DEVFREQ_DIR/max_freq" ] || return
  target_min="$1"
  target_max="$2"
  stock_min="$3"
  stock_max="$4"
  [ -z "$target_min" ] && target_min="$stock_min"
  [ -z "$target_max" ] && target_max="$stock_max"
  [ "$target_min" -gt "$target_max" ] && target_min="$target_max"

  echo "$stock_min" > "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null
  echo "$stock_max" > "$GPU_DEVFREQ_DIR/max_freq" 2>/dev/null
  echo "$target_max" > "$GPU_DEVFREQ_DIR/max_freq" 2>/dev/null
  echo "$target_min" > "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null
}

MSM_PERF_MIN="/sys/module/msm_performance/parameters/cpu_min_freq"
MSM_PERF_MAX="/sys/module/msm_performance/parameters/cpu_max_freq"
ACTIVE_MSM_MIN=""
ACTIVE_MSM_MAX=""
ACTIVE_CPU_TARGETS=""
ACTIVE_GPU_MIN=""
ACTIVE_GPU_MAX=""

apply_msm_perf_specs() {
  if [ -w "$MSM_PERF_MAX" ] && [ -n "$ACTIVE_MSM_MAX" ]; then
    echo "$ACTIVE_MSM_MAX" > "$MSM_PERF_MAX" 2>/dev/null
  fi
  if [ -w "$MSM_PERF_MIN" ] && [ -n "$ACTIVE_MSM_MIN" ]; then
    echo "$ACTIVE_MSM_MIN" > "$MSM_PERF_MIN" 2>/dev/null
  fi
}

reset_msm_perf_specs() {
  ACTIVE_MSM_MIN=""
  ACTIVE_MSM_MAX=""
  ACTIVE_CPU_TARGETS=""
  ACTIVE_GPU_MIN=""
  ACTIVE_GPU_MAX=""
  if [ -w "$MSM_PERF_MIN" ] || [ -w "$MSM_PERF_MAX" ]; then
    zmin=""
    zmax=""
    for cdir in /sys/devices/system/cpu/cpu[0-9]*; do
      cname="$(basename "$cdir")"
      cnum="${cname#cpu}"
      case "$cnum" in ''|*[!0-9]*) continue ;; esac
      zmin="${zmin}${zmin:+ }${cnum}:0"
      zmax="${zmax}${zmax:+ }${cnum}:4294967295"
    done
    [ -w "$MSM_PERF_MIN" ] && [ -n "$zmin" ] && echo "$zmin" > "$MSM_PERF_MIN" 2>/dev/null
    [ -w "$MSM_PERF_MAX" ] && [ -n "$zmax" ] && echo "$zmax" > "$MSM_PERF_MAX" 2>/dev/null
  fi
}

# [SHARK-PATCH] v1.8.2: Keep Eco/SolarCore/Ludicrous active when Qualcomm perf@2.2-service clears cpu_min_freq after touch boost
enforce_active_profile() {
  if [ "$CURRENT_PROFILE" != "BALANCED" ]; then
    need_reapply=0
    for entry in $ACTIVE_CPU_TARGETS; do
      pname="$(echo "$entry" | cut -d: -f1)"
      tmin="$(echo "$entry" | cut -d: -f2)"
      tmax="$(echo "$entry" | cut -d: -f3)"
      pol="/sys/devices/system/cpu/cpufreq/${pname}"
      [ -d "$pol" ] || continue
      if [ "$CURRENT_PROFILE" = "ECO" ]; then
        cmax="$(cat "$pol/scaling_max_freq" 2>/dev/null)"
        if [ -n "$cmax" ] && [ "$cmax" -gt "$tmax" ] 2>/dev/null; then
          need_reapply=1
          echo "$tmax" > "$pol/scaling_max_freq" 2>/dev/null
        fi
      else
        cmin="$(cat "$pol/scaling_min_freq" 2>/dev/null)"
        if [ -n "$cmin" ] && [ "$cmin" -lt "$tmin" ] 2>/dev/null; then
          need_reapply=1
          echo "$tmin" > "$pol/scaling_min_freq" 2>/dev/null
        fi
      fi
    done
    if [ "$need_reapply" -eq 1 ]; then
      apply_msm_perf_specs
    fi
  fi
  if [ -n "$GPU_DEVFREQ_DIR" ]; then
    if [ "$GPU_TUNER_MODE" = "POWER_SAVING" ] && [ -n "$GPU_TUNER_MAX" ]; then
      cgmax="$(cat "$GPU_DEVFREQ_DIR/max_freq" 2>/dev/null)"
      [ -n "$cgmax" ] && [ "$cgmax" -gt "$GPU_TUNER_MAX" ] 2>/dev/null && echo "$GPU_TUNER_MAX" > "$GPU_DEVFREQ_DIR/max_freq" 2>/dev/null
    elif [ "$GPU_TUNER_MODE" = "HIGH_QUALITY" ] && [ -n "$GPU_TUNER_MIN" ]; then
      cgmin="$(cat "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null)"
      [ -n "$cgmin" ] && [ "$cgmin" -lt "$GPU_TUNER_MIN" ] 2>/dev/null && echo "$GPU_TUNER_MIN" > "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null
    elif [ "$CURRENT_PROFILE" != "BALANCED" ] && [ -n "$ACTIVE_GPU_MIN" ] && [ -n "$ACTIVE_GPU_MAX" ]; then
      if [ "$CURRENT_PROFILE" = "ECO" ]; then
        cgmax="$(cat "$GPU_DEVFREQ_DIR/max_freq" 2>/dev/null)"
        [ -n "$cgmax" ] && [ "$cgmax" -gt "$ACTIVE_GPU_MAX" ] 2>/dev/null && echo "$ACTIVE_GPU_MAX" > "$GPU_DEVFREQ_DIR/max_freq" 2>/dev/null
      else
        cgmin="$(cat "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null)"
        [ -n "$cgmin" ] && [ "$cgmin" -lt "$ACTIVE_GPU_MIN" ] 2>/dev/null && echo "$ACTIVE_GPU_MIN" > "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null
      fi
    elif [ "$AFME_GPU_FLOOR_ACTIVE" -eq 1 ] && [ -n "$AFME_GPU_FLOOR_MIN" ]; then
      cgmin="$(cat "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null)"
      [ -n "$cgmin" ] && [ "$cgmin" -lt "$AFME_GPU_FLOOR_MIN" ] 2>/dev/null && echo "$AFME_GPU_FLOOR_MIN" > "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null
    fi
  fi
}

apply_game_profile() {
  profile="$1"
  reset_msm_perf_specs
  msm_min_spec=""
  msm_max_spec=""
  cpu_targets=""
  pol_idx=0
  for pol in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -d "$pol" ] || continue
    [ -r "$pol/scaling_available_frequencies" ] || continue
    pname="$(basename "$pol")"
    def="$(get_default_line "CPU_${pname}")"
    [ -z "$def" ] && continue
    stock_min="$(echo "$def" | cut -d: -f1)"
    stock_max="$(echo "$def" | cut -d: -f2)"
    stock_gov="$(echo "$def" | cut -d: -f3)"
    avail_raw="$(cat "$pol/scaling_available_frequencies" 2>/dev/null)"
    [ -z "$avail_raw" ] && continue
    avail_sorted="$(sort_freqs_asc "$avail_raw")"
    rel_cpus="$(cat "$pol/related_cpus" 2>/dev/null)"
    [ -z "$rel_cpus" ] && rel_cpus="${pname#policy}"
    tmin="$stock_min"
    tmax="$stock_max"

    case "$profile" in
      ECO)
        if [ "$pol_idx" -eq 0 ]; then
          tmax="$(pick_freq_pct "$avail_sorted" 75)"
        elif [ "$pol_idx" -eq 1 ]; then
          tmax="$(pick_freq_pct "$avail_sorted" 60)"
        else
          tmax="$(pick_freq_pct "$avail_sorted" 55)"
        fi
        [ -n "$stock_gov" ] && echo "$stock_gov" > "$pol/scaling_governor" 2>/dev/null
        write_cpu_policy_limits "$pol" "$stock_min" "$tmax" "$stock_min" "$stock_max"
        for cid in $rel_cpus; do
          msm_min_spec="${msm_min_spec}${msm_min_spec:+ }${cid}:0"
          msm_max_spec="${msm_max_spec}${msm_max_spec:+ }${cid}:${tmax}"
        done
        ;;
      BALANCED)
        [ -n "$stock_gov" ] && echo "$stock_gov" > "$pol/scaling_governor" 2>/dev/null
        write_cpu_policy_limits "$pol" "$stock_min" "$stock_max" "$stock_min" "$stock_max"
        ;;
      SOLARCORE)
        if [ "$pol_idx" -eq 0 ]; then
          tmin="$(pick_freq_pct "$avail_sorted" 55)"
        elif [ "$pol_idx" -eq 1 ]; then
          tmin="$(pick_freq_pct "$avail_sorted" 35)"
        else
          tmin="$(pick_freq_pct "$avail_sorted" 30)"
        fi
        [ -n "$stock_gov" ] && echo "$stock_gov" > "$pol/scaling_governor" 2>/dev/null
        write_cpu_policy_limits "$pol" "$tmin" "$stock_max" "$stock_min" "$stock_max"
        for cid in $rel_cpus; do
          msm_min_spec="${msm_min_spec}${msm_min_spec:+ }${cid}:${tmin}"
          msm_max_spec="${msm_max_spec}${msm_max_spec:+ }${cid}:4294967295"
        done
        ;;
      LUDICROUS)
        if [ "$pol_idx" -eq 0 ]; then
          tmin="$(pick_freq_pct "$avail_sorted" 70)"
        elif [ "$pol_idx" -eq 1 ]; then
          tmin="$(pick_freq_pct "$avail_sorted" 58)"
        else
          tmin="$(pick_freq_pct "$avail_sorted" 55)"
        fi
        [ -n "$stock_gov" ] && echo "$stock_gov" > "$pol/scaling_governor" 2>/dev/null
        write_cpu_policy_limits "$pol" "$tmin" "$stock_max" "$stock_min" "$stock_max"
        for cid in $rel_cpus; do
          msm_min_spec="${msm_min_spec}${msm_min_spec:+ }${cid}:${tmin}"
          msm_max_spec="${msm_max_spec}${msm_max_spec:+ }${cid}:4294967295"
        done
        ;;
    esac
    cpu_targets="${cpu_targets}${cpu_targets:+ }${pname}:${tmin}:${tmax}"
    pol_idx=$((pol_idx + 1))
  done

  if [ "$profile" != "BALANCED" ]; then
    ACTIVE_MSM_MIN="$msm_min_spec"
    ACTIVE_MSM_MAX="$msm_max_spec"
    ACTIVE_CPU_TARGETS="$cpu_targets"
    apply_msm_perf_specs
  fi

  if [ -n "$GPU_DEVFREQ_DIR" ]; then
    gdef="$(get_default_line "GPU")"
    if [ -n "$gdef" ]; then
      gstock_min="$(echo "$gdef" | cut -d: -f1)"
      gstock_max="$(echo "$gdef" | cut -d: -f2)"
      gstock_gov="$(echo "$gdef" | cut -d: -f3)"
      gavail_raw="$(cat "$GPU_DEVFREQ_DIR/available_frequencies" 2>/dev/null)"
      gavail_sorted="$(sort_freqs_asc "$gavail_raw")"

      case "$profile" in
        ECO)
          gmax="$(pick_freq_pct "$gavail_sorted" 50)"
          [ -n "$gstock_gov" ] && echo "$gstock_gov" > "$GPU_DEVFREQ_DIR/governor" 2>/dev/null
          write_gpu_limits "$gstock_min" "$gmax" "$gstock_min" "$gstock_max"
          ACTIVE_GPU_MIN="$gstock_min"
          ACTIVE_GPU_MAX="$gmax"
          ;;
        BALANCED)
          [ -n "$gstock_gov" ] && echo "$gstock_gov" > "$GPU_DEVFREQ_DIR/governor" 2>/dev/null
          write_gpu_limits "$gstock_min" "$gstock_max" "$gstock_min" "$gstock_max"
          ;;
        SOLARCORE)
          gmin="$(pick_freq_pct "$gavail_sorted" 35)"
          [ -n "$gstock_gov" ] && echo "$gstock_gov" > "$GPU_DEVFREQ_DIR/governor" 2>/dev/null
          write_gpu_limits "$gmin" "$gstock_max" "$gstock_min" "$gstock_max"
          ACTIVE_GPU_MIN="$gmin"
          ACTIVE_GPU_MAX="$gstock_max"
          ;;
        LUDICROUS)
          gmin="$(pick_freq_pct "$gavail_sorted" 70)"
          [ -n "$gstock_gov" ] && echo "$gstock_gov" > "$GPU_DEVFREQ_DIR/governor" 2>/dev/null
          write_gpu_limits "$gmin" "$gstock_max" "$gstock_min" "$gstock_max"
          ACTIVE_GPU_MIN="$gmin"
          ACTIVE_GPU_MAX="$gstock_max"
          ;;
      esac
    fi
  elif [ "$GPU_VENDOR" = "mtk_gpufreqv2" ] && [ -w "/proc/gpufreqv2/fix_target_opp_index" ]; then
    case "$profile" in
      BALANCED)
        echo -1 > /proc/gpufreqv2/fix_target_opp_index 2>/dev/null
        ;;
      LUDICROUS)
        echo 0 > /proc/gpufreqv2/fix_target_opp_index 2>/dev/null
        ;;
    esac
  fi

  CURRENT_PROFILE="$profile"
  LAST_ERR="NONE"
  LAST_EVENT="PROFILE_${profile}"
  log_i "Game Mode applied: ${profile}"
}

restore_setting_key() {
  ns="$1"
  key="$2"
  val="$3"
  if [ -z "$val" ] || [ "$val" = "null" ]; then
    settings delete "$ns" "$key" >/dev/null 2>&1
  else
    settings put "$ns" "$key" "$val" >/dev/null 2>&1
  fi
}

restore_refresh_rate() {
  def_miui="$(get_default_line "REFRESH_MIUI")"
  def_sec_user="$(get_default_line "REFRESH_SEC_USER")"
  def_user="$(get_default_line "REFRESH_USER")"
  def_peak="$(get_default_line "REFRESH_PEAK")"
  def_min="$(get_default_line "REFRESH_MIN")"
  cmd display clear-user-preferred-display-mode >/dev/null 2>&1
  restore_setting_key "secure" "miui_refresh_rate" "$def_miui"
  restore_setting_key "secure" "user_refresh_rate" "$def_sec_user"
  restore_setting_key "system" "user_refresh_rate" "$def_user"
  restore_setting_key "system" "peak_refresh_rate" "$def_peak"
  restore_setting_key "system" "min_refresh_rate" "$def_min"
  CURRENT_REFRESH="AUTO"
  LAST_EVENT="REFRESH_AUTO"
  log_i "Refresh Rate restored to stock (miui=${def_miui:-null}, sec_user=${def_sec_user:-null})"
}

apply_refresh_rate() {
  hz="$1"
  case "$hz" in
    AUTO|0)
      restore_refresh_rate
      ;;
    60|90|120|144)
      # [SHARK-PATCH] v1.8.2: Sync secure user_refresh_rate (HyperOS 4) + user-preferred display mode (locks baseModeId for 60/90/120/144Hz)
      [ -z "$DISP_W" ] && detect_display_size
      settings put secure miui_refresh_rate "$hz" >/dev/null 2>&1
      settings put secure user_refresh_rate "$hz" >/dev/null 2>&1
      settings put system user_refresh_rate "$hz" >/dev/null 2>&1
      settings put system peak_refresh_rate "${hz}.0" >/dev/null 2>&1
      settings put system min_refresh_rate "${hz}.0" >/dev/null 2>&1
      if [ -n "$DISP_W" ] && [ -n "$DISP_H" ]; then
        cmd display set-user-preferred-display-mode "$DISP_W" "$DISP_H" "$hz" >/dev/null 2>&1
      fi
      CURRENT_REFRESH="$hz"
      LAST_ERR="NONE"
      LAST_EVENT="REFRESH_${hz}"
      log_i "Refresh Rate applied: ${hz} Hz (${DISP_W}x${DISP_H})"
      ;;
    *)
      LAST_ERR="INVALID_HZ"
      log_w "Rejected invalid refresh rate: $hz"
      ;;
  esac
}

# [SHARK-PATCH] v1.9-overhaul (Fase 8.3): Hardware 4x4 HWC matrix helper (OpenGL column-major)
apply_sf_matrix_16() {
  [ "$#" -eq 16 ] || return 1
  a1="$1"; a2="$2"; a3="$3"; a4="$4"
  a5="$5"; a6="$6"; a7="$7"; a8="$8"
  shift 8
  service call SurfaceFlinger 1015 i32 1 \
    f "$a1" f "$a2" f "$a3" f "$a4" \
    f "$a5" f "$a6" f "$a7" f "$a8" \
    f "$1" f "$2" f "$3" f "$4" \
    f "$5" f "$6" f "$7" f "$8" >/dev/null 2>&1
}

# [SHARK-PATCH] v1.9-overhaul (Fase 8.7): Linearly interpolate 4x4 HWC matrix between Identity and M by intensity %
apply_hunt_matrix_scaled() {
  pct="$1"
  shift
  if [ "$pct" -ge 100 ] 2>/dev/null || ! command -v awk >/dev/null 2>&1; then
    apply_sf_matrix_16 "$@"
    return $?
  fi
  vals="$(awk -v p="$pct" 'BEGIN {
    a = p / 100.0;
    ia = 1.0 - a;
    id[1] = 1.0; id[6] = 1.0; id[11] = 1.0; id[16] = 1.0;
    for (i = 1; i <= 16; i++) {
      v = ia * (id[i] + 0.0) + a * (ARGV[i] + 0.0);
      printf "%.4f ", v;
    }
    exit;
  }' "$@")"
  if [ -n "$vals" ]; then
    apply_sf_matrix_16 $vals
    return $?
  fi
  apply_sf_matrix_16 "$@"
}

# [SHARK-PATCH] v1.8-companion + v1.9-overhaul (Fase 8.7): Hunt Mode hardware GPU/HWC color matrices with intensity (50/75/100%)
apply_hunt_mode() {
  preset="$1"
  req_int="$2"
  case "$req_int" in
    50|75|100) HUNT_INTENSITY="$req_int" ;;
    '') ;;
    *) ;;
  esac
  pct="${HUNT_INTENSITY:-100}"
  case "$preset" in
    OFF|NONE|0)
      settings put secure accessibility_display_inversion_enabled 0 >/dev/null 2>&1
      HUNT_ACTIVE="OFF"
      if [ "$COLOR_MODE" != "OFF" ] && [ -n "$COLOR_MATRIX" ]; then
        apply_sf_matrix_16 $COLOR_MATRIX
        log_i "Hunt Mode DISABLED (restored active Color Enhancement: ${COLOR_MODE})"
      else
        service call SurfaceFlinger 1015 i32 0 >/dev/null 2>&1
        log_i "Hunt Mode DISABLED (restored identity color transform)"
      fi
      LAST_ERR="NONE"
      LAST_EVENT="HUNT_OFF"
      ;;
    INVERT)
      settings put secure accessibility_display_inversion_enabled 0 >/dev/null 2>&1
      # Soft-negative scaling avoids flat 50% gray collapse at 50% intensity
      inv_d="-1"; inv_o="1"
      if [ "$pct" = "75" ]; then
        inv_d="-0.75"; inv_o="0.875"
      elif [ "$pct" = "50" ]; then
        inv_d="-0.50"; inv_o="0.75"
      fi
      if apply_sf_matrix_16 \
        "$inv_d" 0 0 0 \
        0 "$inv_d" 0 0 \
        0 0 "$inv_d" 0 \
        "$inv_o" "$inv_o" "$inv_o" 1; then
        HUNT_ACTIVE="INVERT"
      else
        settings put secure accessibility_display_inversion_enabled 1 >/dev/null 2>&1
        HUNT_ACTIVE="INVERT"
      fi
      LAST_ERR="NONE"
      LAST_EVENT="HUNT_INVERT_${pct}"
      log_i "Hunt Mode applied: INVERT (${pct}%)"
      ;;
    INVERT_AOSP)
      service call SurfaceFlinger 1015 i32 0 >/dev/null 2>&1
      settings put secure accessibility_display_inversion_enabled 1 >/dev/null 2>&1
      HUNT_ACTIVE="INVERT"
      LAST_ERR="NONE"
      LAST_EVENT="HUNT_INVERT_AOSP"
      log_i "Hunt Mode applied: INVERT (AOSP accessibility engine)"
      ;;
    DARK_BOOST)
      settings put secure accessibility_display_inversion_enabled 0 >/dev/null 2>&1
      apply_hunt_matrix_scaled "$pct" \
        1.12 0 0 0 \
        0 1.12 0 0 \
        0 0 1.08 0 \
        0.14 0.14 0.12 1
      HUNT_ACTIVE="DARK_BOOST"
      LAST_ERR="NONE"
      LAST_EVENT="HUNT_DARK_BOOST_${pct}"
      log_i "Hunt Mode applied: DARK_BOOST (${pct}%)"
      ;;
    HIGH_CONTRAST)
      settings put secure accessibility_display_inversion_enabled 0 >/dev/null 2>&1
      apply_hunt_matrix_scaled "$pct" \
        1.556 -0.091 -0.091 0 \
        -0.305 1.342 -0.305 0 \
        -0.031 -0.031 1.616 0 \
        -0.11 -0.11 -0.11 1
      HUNT_ACTIVE="HIGH_CONTRAST"
      LAST_ERR="NONE"
      LAST_EVENT="HUNT_HIGH_CONTRAST_${pct}"
      log_i "Hunt Mode applied: HIGH_CONTRAST (${pct}%)"
      ;;
    THERMAL)
      settings put secure accessibility_display_inversion_enabled 0 >/dev/null 2>&1
      apply_hunt_matrix_scaled "$pct" \
        1.45 0.15 0.05 0 \
        -0.15 0.70 0.15 0 \
        -0.15 0.10 0.78 0 \
        0 0 0.04 1
      HUNT_ACTIVE="THERMAL"
      LAST_ERR="NONE"
      LAST_EVENT="HUNT_THERMAL_${pct}"
      log_i "Hunt Mode applied: THERMAL (${pct}%)"
      ;;
    NIGHT_VISION)
      settings put secure accessibility_display_inversion_enabled 0 >/dev/null 2>&1
      apply_hunt_matrix_scaled "$pct" \
        0.08 0.42 0.06 0 \
        0.12 0.85 0.14 0 \
        0.04 0.22 0.08 0 \
        0 0.08 0 1
      HUNT_ACTIVE="NIGHT_VISION"
      LAST_ERR="NONE"
      LAST_EVENT="HUNT_NIGHT_VISION_${pct}"
      log_i "Hunt Mode applied: NIGHT_VISION (${pct}%)"
      ;;
    *)
      LAST_ERR="INVALID_HUNT"
      log_w "Rejected invalid Hunt Mode preset: $preset"
      ;;
  esac
}

# [SHARK-PATCH] v1.9-overhaul: HyperOS 4 Game Turbo ONEKEYCLEAN engine (broadcast com.android.systemui.taskmanager.Clear + safe am kill-all)
apply_clean_ram() {
  game_pkg="$1"
  # Strict package-name allowlist validation
  case "$game_pkg" in
    *[!a-zA-Z0-9._]*) game_pkg="" ;;
  esac

  wl="com.blackshark.gamedock,com.blackshark.gamelauncher,com.blackshark.performancemaster,com.blackshark.barrage,com.blackshark.discovery,com.blackshark.gamesupport,com.blackshark.bsperipheral,com.blackshark.sharkman,com.miui.securitycenter,com.miui.securityadd,com.miui.screenrecorder,com.miui.vpnsdkmanager,com.xiaomi.gamecenter,com.xiaomi.migameservice,com.xiaomi.macro,com.xiaomi.barrage,com.mi.health,com.xiaomi.wearable,com.tencent.soter.soterserver,org.ifaa.aidl.manager,com.miui.msa.global"
  if [ -n "$game_pkg" ]; then
    wl="${game_pkg},${wl}"
  fi

  # 1. Official HyperOS SystemUI / SecurityCenter one-key RAM cleaner broadcast (as uid=0)
  am broadcast -a com.android.systemui.taskmanager.Clear \
    --ei clean_type 0 \
    --esal protected_pkgnames "$wl" >/dev/null 2>&1

  # 2. Universal safe background/cached process reclaim (never touches foreground game or active Shark services)
  am kill-all >/dev/null 2>&1

  LAST_ERR="NONE"
  LAST_EVENT="CLEAN_RAM"
  log_i "CleanRAM executed (protected=${game_pkg:-none})"
}

# [SHARK-PATCH] v1.9-overhaul (Fase 8.3): Color Enhancement (HyperOS PQ SurfaceFlinger 31106 + calibrated 4x4 HWC matrix 1015)
apply_color_preset() {
  preset="$1"
  pkg="$2"
  case "$pkg" in
    *[!a-zA-Z0-9._]*) pkg="" ;;
  esac

  case "$preset" in
    OFF|NONE|0)
      COLOR_MODE="OFF"
      COLOR_PKG=""
      COLOR_MATRIX=""
      service call SurfaceFlinger 31106 s16 "" i32 0 i32 0 >/dev/null 2>&1
      if [ "$HUNT_ACTIVE" = "OFF" ]; then
        service call SurfaceFlinger 1015 i32 0 >/dev/null 2>&1
      fi
      LAST_ERR="NONE"
      LAST_EVENT="COLOR_OFF"
      log_i "Color Enhancement DISABLED"
      ;;
    BRIGHT_COLORED|1)
      COLOR_MODE="BRIGHT_COLORED"
      COLOR_PKG="$pkg"
      COLOR_MATRIX="1.3020 -0.0708 -0.0708 0 -0.2380 1.1348 -0.2380 0 -0.0240 -0.0240 1.3488 0 -0.020 -0.020 -0.020 1"
      service call SurfaceFlinger 31106 s16 "$pkg" i32 1 i32 1 >/dev/null 2>&1
      if [ "$HUNT_ACTIVE" = "OFF" ]; then
        apply_sf_matrix_16 $COLOR_MATRIX
      fi
      LAST_ERR="NONE"
      LAST_EVENT="COLOR_BRIGHT_COLORED"
      log_i "Color Enhancement applied: BRIGHT_COLORED (pkg=${pkg:-none})"
      ;;
    BRIGHT|2)
      COLOR_MODE="BRIGHT"
      COLOR_PKG="$pkg"
      COLOR_MATRIX="1.1602 -0.0270 -0.0270 0 -0.0910 1.0962 -0.0910 0 -0.0092 -0.0092 1.1780 0 0.080 0.080 0.080 1"
      service call SurfaceFlinger 31106 s16 "$pkg" i32 2 i32 1 >/dev/null 2>&1
      if [ "$HUNT_ACTIVE" = "OFF" ]; then
        apply_sf_matrix_16 $COLOR_MATRIX
      fi
      LAST_ERR="NONE"
      LAST_EVENT="COLOR_BRIGHT"
      log_i "Color Enhancement applied: BRIGHT (pkg=${pkg:-none})"
      ;;
    VIVID|3)
      COLOR_MODE="VIVID"
      COLOR_PKG="$pkg"
      COLOR_MATRIX="1.5170 -0.1018 -0.1018 0 -0.3424 1.2764 -0.3424 0 -0.0346 -0.0346 1.5842 0 -0.040 -0.040 -0.040 1"
      service call SurfaceFlinger 31106 s16 "$pkg" i32 3 i32 1 >/dev/null 2>&1
      if [ "$HUNT_ACTIVE" = "OFF" ]; then
        apply_sf_matrix_16 $COLOR_MATRIX
      fi
      LAST_ERR="NONE"
      LAST_EVENT="COLOR_VIVID"
      log_i "Color Enhancement applied: VIVID (pkg=${pkg:-none})"
      ;;
    *)
      LAST_ERR="INVALID_COLOR_PRESET"
      log_w "Rejected invalid Color Enhancement preset: $preset"
      ;;
  esac
}

# [SHARK-PATCH] v1.9-overhaul (Fase 8.3): Custom 4x4 HWC color matrix (validated strictly as 16 floats)
apply_color_matrix() {
  if [ "$#" -ne 16 ]; then
    LAST_ERR="INVALID_COLOR_MATRIX"
    log_w "Rejected COLOR_MATRIX with $# values (expected 16)"
    return 1
  fi
  for tok in "$@"; do
    case "$tok" in
      ''|*[!0-9.-]*|*.*.*|*--*|*-)
        LAST_ERR="INVALID_COLOR_MATRIX"
        log_w "Rejected invalid float token in COLOR_MATRIX: $tok"
        return 1
        ;;
    esac
  done
  COLOR_MODE="CUSTOM"
  COLOR_MATRIX="$*"
  service call SurfaceFlinger 31106 s16 "" i32 0 i32 0 >/dev/null 2>&1
  if [ "$HUNT_ACTIVE" = "OFF" ]; then
    apply_sf_matrix_16 "$@"
  fi
  LAST_ERR="NONE"
  LAST_EVENT="COLOR_CUSTOM"
  log_i "Color Enhancement applied: CUSTOM matrix"
}

# [SHARK-PATCH] v1.9-overhaul (Fase 8.3): GPU Control Panel (Adreno kgsl-3d0 + Devfreq, NEVER touches thermal_pwrlevel)
apply_gpu_tuner() {
  mode="$1"
  kgsl_dir="/sys/class/kgsl/kgsl-3d0"
  gdef="$(get_default_line "GPU")"
  gstock_min=""
  gstock_max=""
  gavail_sorted=""
  if [ -n "$GPU_DEVFREQ_DIR" ] && [ -n "$gdef" ]; then
    gstock_min="$(echo "$gdef" | cut -d: -f1)"
    gstock_max="$(echo "$gdef" | cut -d: -f2)"
    gavail_sorted="$(sort_freqs_asc "$(cat "$GPU_DEVFREQ_DIR/available_frequencies" 2>/dev/null)")"
  fi

  case "$mode" in
    STANDARD|NORMAL|0)
      if [ -d "$kgsl_dir" ]; then
        [ -w "${kgsl_dir}/force_bus_on" ] && echo 0 > "${kgsl_dir}/force_bus_on" 2>/dev/null
        [ -w "${kgsl_dir}/force_clk_on" ] && echo 0 > "${kgsl_dir}/force_clk_on" 2>/dev/null
        [ -w "${kgsl_dir}/force_no_nap" ] && echo 0 > "${kgsl_dir}/force_no_nap" 2>/dev/null
      fi
      GPU_TUNER_MODE="STANDARD"
      GPU_TUNER_MIN=""
      GPU_TUNER_MAX=""
      if [ -n "$GPU_DEVFREQ_DIR" ] && [ -n "$gstock_min" ] && [ -n "$gstock_max" ]; then
        if [ "$CURRENT_PROFILE" = "BALANCED" ]; then
          write_gpu_limits "$gstock_min" "$gstock_max" "$gstock_min" "$gstock_max"
        elif [ -n "$ACTIVE_GPU_MIN" ] && [ -n "$ACTIVE_GPU_MAX" ]; then
          write_gpu_limits "$ACTIVE_GPU_MIN" "$ACTIVE_GPU_MAX" "$gstock_min" "$gstock_max"
        else
          write_gpu_limits "$gstock_min" "$gstock_max" "$gstock_min" "$gstock_max"
        fi
      fi
      LAST_ERR="NONE"
      LAST_EVENT="GPU_STANDARD"
      log_i "GPU Tuner applied: STANDARD"
      ;;
    POWER_SAVING|1)
      if [ -d "$kgsl_dir" ]; then
        [ -w "${kgsl_dir}/force_bus_on" ] && echo 0 > "${kgsl_dir}/force_bus_on" 2>/dev/null
        [ -w "${kgsl_dir}/force_clk_on" ] && echo 0 > "${kgsl_dir}/force_clk_on" 2>/dev/null
        [ -w "${kgsl_dir}/force_no_nap" ] && echo 0 > "${kgsl_dir}/force_no_nap" 2>/dev/null
      fi
      GPU_TUNER_MODE="POWER_SAVING"
      GPU_TUNER_MIN="$gstock_min"
      GPU_TUNER_MAX=""
      if [ -n "$GPU_DEVFREQ_DIR" ] && [ -n "$gavail_sorted" ]; then
        gcap="$(pick_freq_pct "$gavail_sorted" 50)"
        [ -n "$gcap" ] && GPU_TUNER_MAX="$gcap"
        write_gpu_limits "$gstock_min" "${gcap:-$gstock_max}" "$gstock_min" "$gstock_max"
      fi
      LAST_ERR="NONE"
      LAST_EVENT="GPU_POWER_SAVING"
      log_i "GPU Tuner applied: POWER_SAVING (max=${GPU_TUNER_MAX:-stock})"
      ;;
    HIGH_QUALITY|2)
      if [ -d "$kgsl_dir" ]; then
        [ -w "${kgsl_dir}/force_bus_on" ] && echo 1 > "${kgsl_dir}/force_bus_on" 2>/dev/null
        [ -w "${kgsl_dir}/force_clk_on" ] && echo 1 > "${kgsl_dir}/force_clk_on" 2>/dev/null
        [ -w "${kgsl_dir}/force_no_nap" ] && echo 1 > "${kgsl_dir}/force_no_nap" 2>/dev/null
      fi
      GPU_TUNER_MODE="HIGH_QUALITY"
      GPU_TUNER_MIN=""
      GPU_TUNER_MAX="$gstock_max"
      if [ -n "$GPU_DEVFREQ_DIR" ] && [ -n "$gavail_sorted" ]; then
        gfloor="$(pick_freq_pct "$gavail_sorted" 60)"
        [ -n "$gfloor" ] && GPU_TUNER_MIN="$gfloor"
        write_gpu_limits "${gfloor:-$gstock_min}" "$gstock_max" "$gstock_min" "$gstock_max"
      fi
      LAST_ERR="NONE"
      LAST_EVENT="GPU_HIGH_QUALITY"
      log_i "GPU Tuner applied: HIGH_QUALITY (min=${GPU_TUNER_MIN:-stock}, force_no_nap=1)"
      ;;
    *)
      LAST_ERR="INVALID_GPU_TUNER"
      log_w "Rejected invalid GPU Tuner mode: $mode"
      ;;
  esac
}

# [SHARK-PATCH] v2.0-phase9b: Unified Display Controller (#01 Multi-Ratio Downscaler + #02 iPad View 4:3)
round8() {
  r_val="$1"
  echo $(( ((r_val + 4) / 8) * 8 ))
}

scale_to_pct() {
  case "$1" in
    1|1.0|100|NATIVE|native) echo 100 ;;
    0.85|85) echo 85 ;;
    0.8|0.80|80) echo 80 ;;
    0.75|75) echo 75 ;;
    0.7|0.70|70) echo 70 ;;
    0.65|65) echo 65 ;;
    0.55|55) echo 55 ;;
    *) echo "" ;;
  esac
}

apply_disp_reset() {
  d_reason="${1:-DISP_RESET}"
  if [ "$DISP_WM_OVERRIDDEN" -eq 1 ] || [ "$d_reason" = "DISP_RESET" ]; then
    wm size reset >/dev/null 2>&1
    wm density reset >/dev/null 2>&1
  fi
  DISP_WM_OVERRIDDEN=0
  DISP_MODE="NATIVE"
  DISP_SCALE="1.0"
  if [ -n "$PHYS_W" ] && [ -n "$PHYS_H" ]; then
    DISP_CUR_W="$PHYS_W"
    DISP_CUR_H="$PHYS_H"
  fi
  [ -n "$PHYS_DPI" ] && DISP_CUR_DPI="$PHYS_DPI"
  LAST_ERR="NONE"
  LAST_EVENT="$d_reason"
  log_i "Display reset to physical native (${DISP_CUR_W}x${DISP_CUR_H} @ ${DISP_CUR_DPI} dpi, reason=${d_reason})"
}

apply_game_downscale() {
  pkg="$1"
  factor="$2"
  case "$pkg" in
    ''|*[!a-zA-Z0-9._]*)
      LAST_ERR="INVALID_PKG"
      log_w "Rejected invalid package for GAME_DOWNSCALE: $pkg"
      return 1
      ;;
    *.*) ;;
    *)
      LAST_ERR="INVALID_PKG"
      log_w "Rejected non-qualified package for GAME_DOWNSCALE: $pkg"
      return 1
      ;;
  esac
  case "$factor" in
    disable|OFF|off|0|1|1.0)
      if [ "$DISP_WM_OVERRIDDEN" -eq 1 ]; then
        apply_disp_reset "DISP_RESET_SWITCH"
      fi
      cmd game set --downscale disable "$pkg" >/dev/null 2>&1
      cmd game reset "$pkg" >/dev/null 2>&1
      DISP_MODE="NATIVE"
      DISP_SCALE="1.0"
      DISP_APP_PKG=""
      LAST_ERR="NONE"
      LAST_EVENT="DOWNSCALE_OFF"
      log_i "Game Downscale DISABLED for ${pkg}"
      ;;
    0.85|0.8|0.75|0.7|0.65|0.55)
      # Conflict guard: clear any active wm override before applying per-app downscale
      if [ "$DISP_WM_OVERRIDDEN" -eq 1 ]; then
        apply_disp_reset "DISP_RESET_SWITCH"
      fi
      cmd game set --downscale "$factor" "$pkg" >/dev/null 2>&1
      cmd game mode performance "$pkg" >/dev/null 2>&1
      DISP_MODE="PER_APP"
      DISP_SCALE="$factor"
      DISP_APP_PKG="$pkg"
      LAST_ERR="NONE"
      LAST_EVENT="DOWNSCALE_${factor}"
      log_i "Game Downscale set to ${factor}x (performance mode) for ${pkg}"
      ;;
    *)
      LAST_ERR="INVALID_DOWNSCALE"
      log_w "Rejected invalid GAME_DOWNSCALE factor: $factor"
      return 1
      ;;
  esac
}

apply_disp_mode() {
  d_mode="$1"
  d_scale="$2"
  d_pkg="$3"

  if [ -z "$PHYS_W" ] || [ -z "$PHYS_H" ]; then
    detect_display_size
  fi
  if [ -z "$PHYS_W" ] || [ -z "$PHYS_H" ] || [ "$PHYS_W" -le 0 ] || [ "$PHYS_H" -le 0 ] 2>/dev/null; then
    LAST_ERR="NO_PHYS_DISPLAY"
    log_w "DISP_APPLY aborted: physical display dimensions unavailable"
    return 1
  fi

  case "$d_pkg" in
    *[!a-zA-Z0-9._]*) d_pkg="" ;;
  esac

  case "$d_mode" in
    NATIVE|OFF|RESET)
      apply_disp_reset "DISP_NATIVE"
      if [ -n "$d_pkg" ]; then
        cmd game set --downscale disable "$d_pkg" >/dev/null 2>&1
        cmd game reset "$d_pkg" >/dev/null 2>&1
      fi
      DISP_APP_PKG=""
      return 0
      ;;
    GLOBAL_SCALE|IPAD_4_3|HYBRID_4_3)
      ;;
    *)
      LAST_ERR="INVALID_DISP_MODE"
      log_w "Rejected invalid DISP_APPLY mode: $d_mode"
      return 1
      ;;
  esac

  [ -z "$d_scale" ] && d_scale="1.0"
  if [ "$d_mode" = "IPAD_4_3" ]; then
    d_scale="1.0"
  fi
  pct="$(scale_to_pct "$d_scale")"
  if [ -z "$pct" ]; then
    LAST_ERR="INVALID_DISP_SCALE"
    log_w "Rejected invalid DISP_APPLY scale: $d_scale"
    return 1
  fi

  if [ "$d_mode" = "GLOBAL_SCALE" ] && [ "$pct" -eq 100 ]; then
    apply_disp_reset "DISP_NATIVE"
    return 0
  fi

  # Conflict guard: clear any per-app GameManager downscale before applying global wm override
  if [ -n "$d_pkg" ]; then
    cmd game set --downscale disable "$d_pkg" >/dev/null 2>&1
  elif [ -n "$DISP_APP_PKG" ]; then
    cmd game set --downscale disable "$DISP_APP_PKG" >/dev/null 2>&1
  fi
  DISP_APP_PKG=""

  if [ "$PHYS_W" -le "$PHYS_H" ]; then
    p_short="$PHYS_W"
    p_long="$PHYS_H"
    phys_portrait=1
  else
    p_short="$PHYS_H"
    p_long="$PHYS_W"
    phys_portrait=0
  fi

  if [ "$d_mode" = "GLOBAL_SCALE" ]; then
    t_short="$(round8 $(( (p_short * pct) / 100 )))"
    t_long="$(round8 $(( (p_long * pct) / 100 )))"
    t_dpi=$(( (PHYS_DPI * pct) / 100 ))
  else
    # IPAD_4_3 or HYBRID_4_3
    if [ "$PHYS_IS_TABLET" -eq 1 ] && [ "$d_mode" = "IPAD_4_3" ]; then
      apply_disp_reset "DISP_TABLET_NATIVE"
      LAST_ERR="ALREADY_TABLET_RATIO"
      log_i "iPad View 4:3 skipped on tablet aspect (${PHYS_W}x${PHYS_H}) — preserving native"
      return 0
    fi
    t_short="$(round8 $(( (p_short * pct) / 100 )))"
    t_long="$(round8 $(( (t_short * 4) / 3 )))"
    # Keep 4:3 HUD/UI crisp (~82% of physical DPI scaled by pct -> 360 dpi on 440 dpi phone at 1.0x, 270 dpi at 0.75x)
    t_dpi=$(( (PHYS_DPI * 82 * pct) / 10000 ))
  fi

  # Hard safety clamps against invalid/unusable resolution or DPI
  [ "$t_short" -lt 480 ] && t_short=480
  [ "$t_long" -lt 640 ] && t_long=640
  [ "$t_dpi" -lt 180 ] && t_dpi=180
  [ "$t_dpi" -gt 640 ] && t_dpi=640

  if [ "$phys_portrait" -eq 1 ]; then
    t_w="$t_short"
    t_h="$t_long"
  else
    t_w="$t_long"
    t_h="$t_short"
  fi

  wm size "${t_w}x${t_h}" >/dev/null 2>&1
  wm density "$t_dpi" >/dev/null 2>&1

  DISP_WM_OVERRIDDEN=1
  DISP_MODE="$d_mode"
  DISP_SCALE="$d_scale"
  DISP_CUR_W="$t_w"
  DISP_CUR_H="$t_h"
  DISP_CUR_DPI="$t_dpi"
  LAST_ERR="NONE"
  LAST_EVENT="DISP_${d_mode}_${t_w}x${t_h}"
  log_i "Unified Display applied: mode=${d_mode} scale=${d_scale} (${t_w}x${t_h} @ ${t_dpi} dpi, phys=${PHYS_W}x${PHYS_H}@${PHYS_DPI})"
  return 0
}

# [SHARK-PATCH] v1.9-overhaul (Fase 8.4): HyperOS Touch HAL root fallback & failsafe (miui.util.ITouchFeature via shark_touch_helper.dex)
apply_touch_set() {
  mode="$1"
  val="$2"
  case "$mode" in
    0|1|2|3|4|5|7|1116|10001|10002|10003|10004) ;;
    *)
      LAST_ERR="INVALID_TOUCH_MODE"
      log_w "Rejected invalid TOUCH_SET mode: $mode"
      return 1
      ;;
  esac
  case "$val" in
    ''|*[!0-9]*)
      LAST_ERR="INVALID_TOUCH_VAL"
      log_w "Rejected invalid TOUCH_SET val: $val"
      return 1
      ;;
  esac
  if [ "$val" -gt 100 ] 2>/dev/null; then
    LAST_ERR="INVALID_TOUCH_VAL"
    log_w "Rejected out-of-range TOUCH_SET val: $val"
    return 1
  fi
  if [ ! -r "$TOUCH_HELPER_DEX" ]; then
    LAST_ERR="TOUCH_HELPER_MISSING"
    log_w "Missing touch helper DEX: $TOUCH_HELPER_DEX"
    return 1
  fi
  if CLASSPATH="$TOUCH_HELPER_DEX" app_process /system/bin com.blackshark.gamedock.SharkTouchCli set "$mode" "$val" >/dev/null 2>&1; then
    if [ "$mode" = "0" ]; then
      if [ "$val" -gt 0 ] 2>/dev/null; then
        TOUCH_GAME_ACTIVE=1
      else
        TOUCH_GAME_ACTIVE=0
      fi
    elif [ "$val" -gt 0 ] 2>/dev/null; then
      TOUCH_GAME_ACTIVE=1
    fi
    LAST_ERR="NONE"
    LAST_EVENT="TOUCH_SET_${mode}_${val}"
    log_i "Touch HAL (root) set mode=${mode} val=${val}"
    return 0
  fi
  LAST_ERR="TOUCH_HAL_FAILED"
  log_w "Touch HAL (root) failed: mode=${mode} val=${val}"
  return 1
}

apply_touch_reset() {
  if [ -r "$TOUCH_HELPER_DEX" ]; then
    CLASSPATH="$TOUCH_HELPER_DEX" app_process /system/bin com.blackshark.gamedock.SharkTouchCli reset 0 >/dev/null 2>&1
  fi
  TOUCH_GAME_ACTIVE=0
  LAST_ERR="NONE"
  LAST_EVENT="TOUCH_RESET"
  log_i "Touch HAL reset to factory defaults"
}

# [SHARK-PATCH] v1.9-overhaul (Fase 8.6): Real HyperOS Network Controls (WLAN Low-Latency, TCP Game Priority, Background Traffic Limit)
resolve_pkg_uid() {
  rpkg="$1"
  [ -z "$rpkg" ] && return 1
  ruid=""
  if [ -d "/data/user/0/${rpkg}" ]; then
    ruid="$(stat -c '%u' "/data/user/0/${rpkg}" 2>/dev/null)"
  fi
  case "$ruid" in
    ''|*[!0-9]*)
      ruid="$(cmd package list packages -U "$rpkg" 2>/dev/null | grep "package:${rpkg} " | head -n 1 | sed 's/.*uid://')"
      ;;
  esac
  case "$ruid" in
    ''|*[!0-9]*) return 1 ;;
  esac
  if [ "$ruid" -lt 10000 ] 2>/dev/null; then
    return 1
  fi
  echo "$ruid"
  return 0
}

apply_net_low_latency() {
  nmode="$1"
  case "$nmode" in
    ON|on|1)
      cmd wifi force-low-latency-mode enabled >/dev/null 2>&1 || cmd wifi force-hi-perf-mode enabled >/dev/null 2>&1
      NET_LOW_LATENCY_ACTIVE=1
      LAST_ERR="NONE"
      LAST_EVENT="NET_LOW_LAT_ON"
      log_i "WLAN Low-Latency Mode ENABLED (cmd wifi force-low-latency-mode)"
      ;;
    OFF|off|0)
      cmd wifi force-low-latency-mode disabled >/dev/null 2>&1
      cmd wifi force-hi-perf-mode disabled >/dev/null 2>&1
      NET_LOW_LATENCY_ACTIVE=0
      LAST_ERR="NONE"
      LAST_EVENT="NET_LOW_LAT_OFF"
      log_i "WLAN Low-Latency Mode DISABLED"
      ;;
    *)
      LAST_ERR="INVALID_NET_CMD"
      log_w "Rejected invalid NET_LOW_LATENCY arg: $nmode"
      return 1
      ;;
  esac
}

apply_net_game_prio() {
  nmode="$1"
  case "$nmode" in
    ON|on|1)
      if [ "$NET_GAME_PRIO_ACTIVE" -eq 0 ]; then
        if [ -z "$NET_STOCK_TCP_LOW_LAT" ] && [ -r /proc/sys/net/ipv4/tcp_low_latency ]; then
          NET_STOCK_TCP_LOW_LAT="$(cat /proc/sys/net/ipv4/tcp_low_latency 2>/dev/null)"
        fi
        if [ -z "$NET_STOCK_TCP_SLOW_START" ] && [ -r /proc/sys/net/ipv4/tcp_slow_start_after_idle ]; then
          NET_STOCK_TCP_SLOW_START="$(cat /proc/sys/net/ipv4/tcp_slow_start_after_idle 2>/dev/null)"
        fi
        if [ -z "$NET_STOCK_TCP_FASTOPEN" ] && [ -r /proc/sys/net/ipv4/tcp_fastopen ]; then
          NET_STOCK_TCP_FASTOPEN="$(cat /proc/sys/net/ipv4/tcp_fastopen 2>/dev/null)"
        fi
      fi
      [ -w /proc/sys/net/ipv4/tcp_low_latency ] && echo 1 > /proc/sys/net/ipv4/tcp_low_latency 2>/dev/null
      [ -w /proc/sys/net/ipv4/tcp_slow_start_after_idle ] && echo 0 > /proc/sys/net/ipv4/tcp_slow_start_after_idle 2>/dev/null
      [ -w /proc/sys/net/ipv4/tcp_fastopen ] && echo 3 > /proc/sys/net/ipv4/tcp_fastopen 2>/dev/null
      NET_GAME_PRIO_ACTIVE=1
      LAST_ERR="NONE"
      LAST_EVENT="NET_GAME_PRIO_ON"
      log_i "Game Data Priority ENABLED (tcp_low_latency=1, slow_start_after_idle=0, tcp_fastopen=3)"
      ;;
    OFF|off|0)
      if [ -w /proc/sys/net/ipv4/tcp_low_latency ]; then
        echo "${NET_STOCK_TCP_LOW_LAT:-0}" > /proc/sys/net/ipv4/tcp_low_latency 2>/dev/null
      fi
      if [ -w /proc/sys/net/ipv4/tcp_slow_start_after_idle ]; then
        echo "${NET_STOCK_TCP_SLOW_START:-1}" > /proc/sys/net/ipv4/tcp_slow_start_after_idle 2>/dev/null
      fi
      if [ -w /proc/sys/net/ipv4/tcp_fastopen ]; then
        echo "${NET_STOCK_TCP_FASTOPEN:-1}" > /proc/sys/net/ipv4/tcp_fastopen 2>/dev/null
      fi
      NET_GAME_PRIO_ACTIVE=0
      LAST_ERR="NONE"
      LAST_EVENT="NET_GAME_PRIO_OFF"
      log_i "Game Data Priority DISABLED (TCP sysctls restored)"
      ;;
    *)
      LAST_ERR="INVALID_NET_CMD"
      log_w "Rejected invalid NET_GAME_PRIO arg: $nmode"
      return 1
      ;;
  esac
}

apply_net_bg_limit() {
  nmode="$1"
  npkg="$2"
  case "$nmode" in
    ON|on|1)
      if [ -n "$npkg" ]; then
        case "$npkg" in
          *[!a-zA-Z0-9._]*)
            LAST_ERR="INVALID_PKG"
            log_w "Rejected invalid package for NET_BG_LIMIT: $npkg"
            return 1
            ;;
        esac
      fi
      if [ "$NET_BG_LIMIT_ACTIVE" -eq 0 ]; then
        cur_r="$(cmd netpolicy get restrict-background 2>/dev/null)"
        case "$cur_r" in
          *enabled*) NET_BG_PREV_RESTRICT="enabled" ;;
          *) NET_BG_PREV_RESTRICT="disabled" ;;
        esac
      fi
      existing_wl=" $(cmd netpolicy list restrict-background-whitelist 2>/dev/null | tr '\r\n' ' ') "
      for p in "$npkg" com.blackshark.gamedock com.blackshark.gamelauncher com.blackshark.gamesupport com.blackshark.stream com.blackshark.gameassistant com.blackshark.performancemaster com.blackshark.screenrecorder com.blackshark.bsaudio com.blackshark.sharktime com.blackshark.wallpaper; do
        [ -z "$p" ] && continue
        u="$(resolve_pkg_uid "$p")" || continue
        case "$existing_wl" in
          *" $u "*) continue ;;
        esac
        case " $NET_BG_WHITELIST_UIDS " in
          *" $u "*) continue ;;
        esac
        if cmd netpolicy add restrict-background-whitelist "$u" >/dev/null 2>&1; then
          NET_BG_WHITELIST_UIDS="${NET_BG_WHITELIST_UIDS}${NET_BG_WHITELIST_UIDS:+ }${u}"
        fi
      done
      cmd netpolicy set restrict-background true >/dev/null 2>&1
      NET_BG_LIMIT_ACTIVE=1
      NET_BG_GAME_PKG="$npkg"
      LAST_ERR="NONE"
      LAST_EVENT="NET_BG_LIMIT_ON"
      log_i "Background Traffic Limit ENABLED (pkg=${npkg:-none}, prev=${NET_BG_PREV_RESTRICT}, wl_added=${NET_BG_WHITELIST_UIDS:-none})"
      ;;
    OFF|off|0)
      if [ "$NET_BG_LIMIT_ACTIVE" -eq 1 ]; then
        if [ "$NET_BG_PREV_RESTRICT" != "enabled" ]; then
          cmd netpolicy set restrict-background false >/dev/null 2>&1
        fi
        for u in $NET_BG_WHITELIST_UIDS; do
          [ -z "$u" ] && continue
          cmd netpolicy remove restrict-background-whitelist "$u" >/dev/null 2>&1
        done
        log_i "Background Traffic Limit DISABLED (restored prev=${NET_BG_PREV_RESTRICT:-disabled}, wl_removed=${NET_BG_WHITELIST_UIDS:-none})"
      fi
      NET_BG_LIMIT_ACTIVE=0
      NET_BG_PREV_RESTRICT=""
      NET_BG_WHITELIST_UIDS=""
      NET_BG_GAME_PKG=""
      LAST_ERR="NONE"
      LAST_EVENT="NET_BG_LIMIT_OFF"
      ;;
    *)
      LAST_ERR="INVALID_NET_CMD"
      log_w "Rejected invalid NET_BG_LIMIT arg: $nmode"
      return 1
      ;;
  esac
}

# ==================== v2.0 Onda 1: Wireless ADB (#09), Custom Scripts (#13), Edge-Gesture Lock (#07) ====================

ADB_WIFI_ACTIVE=0
ADB_WIFI_PORT=5555
ADB_WIFI_IP=""
ADB_WIFI_POLICY="SCREEN_OFF"
ADB_WIFI_EXPIRE_TS=0
ADB_WIFI_SCREEN_OFF_TICKS=0

EDGE_GUARD_ACTIVE=0
EDGE_GUARD_PREV_GB=""

SCRIPT_HOOKS_ENABLED=0
SCRIPT_SLOT_1=0
SCRIPT_SLOT_2=0
SCRIPT_SLOT_3=0
SCRIPT_SLOT_4=0
SCRIPT_LAST_SLOT=0
SCRIPT_LAST_RC=0
SCRIPT_LAST_OUT=""
SCRIPT_LAST_TS=0
ACTIVE_GAME_PKG=""

detect_wlan_ip() {
  ip_cand="$(ip -4 addr show wlan0 2>/dev/null | awk '/inet /{print $2; exit}' | cut -d/ -f1)"
  if [ -z "$ip_cand" ]; then
    ip_cand="$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src"){print $(i+1); exit}}')"
  fi
  case "$ip_cand" in
    [0-9]*.[0-9]*.[0-9]*.[0-9]*)
      echo "$ip_cand"
      ;;
    *)
      echo ""
      ;;
  esac
}

apply_adb_wifi_on() {
  req_port="$1"
  [ -z "$req_port" ] && req_port=5555
  case "$req_port" in
    ''|*[!0-9]*) req_port=5555 ;;
  esac
  if [ "$req_port" -lt 1024 ] || [ "$req_port" -gt 65535 ]; then
    req_port=5555
  fi
  cur_ip="$(detect_wlan_ip)"
  if [ -z "$cur_ip" ]; then
    ADB_WIFI_IP=""
    LAST_ERR="NO_WIFI"
    LAST_EVENT="ADB_WIFI_NO_WIFI"
    log_w "ADB_WIFI_ON rejected: no active Wi-Fi IPv4 address"
    return 1
  fi
  cur_adb="$(settings get global adb_enabled 2>/dev/null | tr -d '\r\n')"
  if [ "$cur_adb" != "1" ]; then
    settings put global adb_enabled 1 >/dev/null 2>&1
  fi
  setprop service.adb.tcp.port "$req_port" 2>/dev/null
  stop adbd >/dev/null 2>&1
  sleep 0.2
  start adbd >/dev/null 2>&1
  ADB_WIFI_ACTIVE=1
  ADB_WIFI_PORT="$req_port"
  ADB_WIFI_IP="$cur_ip"
  ADB_WIFI_SCREEN_OFF_TICKS=0
  if [ "$ADB_WIFI_POLICY" = "5MIN" ]; then
    now_s="$(date +%s 2>/dev/null || echo 0)"
    ADB_WIFI_EXPIRE_TS=$((now_s + 300))
  else
    ADB_WIFI_EXPIRE_TS=0
  fi
  LAST_ERR="NONE"
  LAST_EVENT="ADB_WIFI_ON_${req_port}"
  log_i "Wireless ADB ENABLED on ${ADB_WIFI_IP}:${ADB_WIFI_PORT} (policy=${ADB_WIFI_POLICY})"
  return 0
}

apply_adb_wifi_off() {
  reason="${1:-ADB_WIFI_OFF}"
  setprop service.adb.tcp.port -1 2>/dev/null
  stop adbd >/dev/null 2>&1
  sleep 0.2
  start adbd >/dev/null 2>&1
  ADB_WIFI_ACTIVE=0
  ADB_WIFI_EXPIRE_TS=0
  ADB_WIFI_SCREEN_OFF_TICKS=0
  ADB_WIFI_IP="$(detect_wlan_ip)"
  LAST_ERR="NONE"
  LAST_EVENT="$reason"
  log_i "Wireless ADB DISABLED (reason=${reason})"
}

apply_adb_wifi_policy() {
  pol="$1"
  case "$pol" in
    SCREEN_OFF|5MIN|MANUAL)
      ADB_WIFI_POLICY="$pol"
      if [ "$ADB_WIFI_ACTIVE" -eq 1 ]; then
        if [ "$ADB_WIFI_POLICY" = "5MIN" ]; then
          now_s="$(date +%s 2>/dev/null || echo 0)"
          ADB_WIFI_EXPIRE_TS=$((now_s + 300))
        else
          ADB_WIFI_EXPIRE_TS=0
        fi
        ADB_WIFI_SCREEN_OFF_TICKS=0
      fi
      LAST_ERR="NONE"
      LAST_EVENT="ADB_WIFI_POLICY_${pol}"
      log_i "Wireless ADB auto-close policy set to ${pol}"
      ;;
    *)
      LAST_ERR="INVALID_ADB_POLICY"
      log_w "Rejected invalid ADB_WIFI_POLICY: $pol"
      return 1
      ;;
  esac
}

apply_edge_guard() {
  emode="$1"
  case "$emode" in
    ON|on|1)
      if [ "$EDGE_GUARD_ACTIVE" -eq 0 ]; then
        EDGE_GUARD_PREV_GB="$(settings get secure gb_boosting 2>/dev/null | tr -d '\r\n')"
      fi
      # [SHARK-PATCH] HyperOS double-swipe gesture protection WITHOUT touching force_fsg_nav_bar (avoids 3-button bar)
      settings put secure gb_boosting 1 >/dev/null 2>&1
      EDGE_GUARD_ACTIVE=1
      LAST_ERR="NONE"
      LAST_EVENT="EDGE_GUARD_ON"
      log_i "HyperOS Edge-Gesture Lock ENABLED (gb_boosting=1, prev=${EDGE_GUARD_PREV_GB:-0})"
      ;;
    OFF|off|0)
      if [ "$EDGE_GUARD_ACTIVE" -eq 1 ]; then
        if [ "$EDGE_GUARD_PREV_GB" != "1" ]; then
          settings put secure gb_boosting 0 >/dev/null 2>&1
        fi
        log_i "HyperOS Edge-Gesture Lock DISABLED (gb_boosting restored)"
      fi
      EDGE_GUARD_ACTIVE=0
      EDGE_GUARD_PREV_GB=""
      LAST_ERR="NONE"
      LAST_EVENT="EDGE_GUARD_OFF"
      ;;
    *)
      LAST_ERR="INVALID_EDGE_CMD"
      log_w "Rejected invalid EDGE_GUARD arg: $emode"
      return 1
      ;;
  esac
}

is_safe_root_script() {
  fpath="$1"
  [ -n "$fpath" ] || return 1
  case "$fpath" in
    *..*) return 1 ;;
  esac
  [ -f "$fpath" ] || return 1
  [ ! -L "$fpath" ] || return 1
  fown="$(stat -c '%u:%g' "$fpath" 2>/dev/null)"
  [ "$fown" = "0:0" ] || return 1
  fmod="$(stat -c '%a' "$fpath" 2>/dev/null)"
  case "$fmod" in
    700|500) return 0 ;;
    *) return 1 ;;
  esac
}

scan_script_slots() {
  s1=0; s2=0; s3=0; s4=0
  [ -f "${SHARK_SCRIPTS_DIR}/slot_1.sh" ] && [ ! -L "${SHARK_SCRIPTS_DIR}/slot_1.sh" ] && s1=1
  [ -f "${SHARK_SCRIPTS_DIR}/slot_2.sh" ] && [ ! -L "${SHARK_SCRIPTS_DIR}/slot_2.sh" ] && s2=1
  [ -f "${SHARK_SCRIPTS_DIR}/slot_3.sh" ] && [ ! -L "${SHARK_SCRIPTS_DIR}/slot_3.sh" ] && s3=1
  [ -f "${SHARK_SCRIPTS_DIR}/slot_4.sh" ] && [ ! -L "${SHARK_SCRIPTS_DIR}/slot_4.sh" ] && s4=1
  echo "${s1},${s2},${s3},${s4}"
}

init_script_templates() {
  mkdir -p "${SHARK_SCRIPTS_DIR}/on_start" "${SHARK_SCRIPTS_DIR}/on_stop" 2>/dev/null
  chown 0:0 "$SHARK_SCRIPTS_DIR" "${SHARK_SCRIPTS_DIR}/on_start" "${SHARK_SCRIPTS_DIR}/on_stop" 2>/dev/null
  chmod 0700 "$SHARK_SCRIPTS_DIR" "${SHARK_SCRIPTS_DIR}/on_start" "${SHARK_SCRIPTS_DIR}/on_stop" 2>/dev/null

  if [ ! -f "${SHARK_SCRIPTS_DIR}/slot_1.sh" ]; then
    cat > "${SHARK_SCRIPTS_DIR}/slot_1.sh" <<'SEOF1'
#!/system/bin/sh
# Slot 1: Drop Linux Page Cache ($1=1 ON / 0 OFF, $2=game package)
if [ "$1" = "1" ]; then
  sync
  echo 3 > /proc/sys/vm/drop_caches 2>/dev/null
  avail_kb="$(awk '/MemAvailable:/{print $2}' /proc/meminfo 2>/dev/null)"
  echo "Page caches dropped (avail $((avail_kb / 1024)) MB)"
else
  echo "Drop caches toggle cleared"
fi
SEOF1
  fi

  if [ ! -f "${SHARK_SCRIPTS_DIR}/slot_2.sh" ]; then
    cat > "${SHARK_SCRIPTS_DIR}/slot_2.sh" <<'SEOF2'
#!/system/bin/sh
# Slot 2: Live Thermal & GPU Clock Snapshot ($1=1 ON / 0 OFF, $2=game package)
bt="$(cat /sys/class/power_supply/battery/temp 2>/dev/null)"
gm="$(cat /sys/class/kgsl/kgsl-3d0/clock_mhz 2>/dev/null)"
c7="$(cat /sys/devices/system/cpu/cpufreq/policy7/scaling_cur_freq 2>/dev/null)"
echo "Bat:${bt:-?}dC GPU:${gm:-?}MHz Prime:${c7:-?}kHz pkg:${2:-home}"
SEOF2
  fi

  if [ ! -f "${SHARK_SCRIPTS_DIR}/slot_3.sh" ]; then
    cat > "${SHARK_SCRIPTS_DIR}/slot_3.sh" <<'SEOF3'
#!/system/bin/sh
# Slot 3: Trim App Caches ($1=1 ON / 0 OFF, $2=game package)
if [ "$1" = "1" ]; then
  pm trim-caches 512M >/dev/null 2>&1
  echo "Trimmed 512M background app caches"
else
  echo "Cache trim cleared"
fi
SEOF3
  fi

  if [ ! -f "${SHARK_SCRIPTS_DIR}/slot_4.sh" ]; then
    cat > "${SHARK_SCRIPTS_DIR}/slot_4.sh" <<'SEOF4'
#!/system/bin/sh
# Slot 4: Custom Root Hook Template ($1=1 ON / 0 OFF, $2=game package)
echo "Custom Slot 4 executed (state=${1:-1}, pkg=${2:-none})"
SEOF4
  fi

  if [ ! -f "${SHARK_SCRIPTS_DIR}/README.txt" ]; then
    cat > "${SHARK_SCRIPTS_DIR}/README.txt" <<'SEOF_README'
Shark Space Custom Root Scripts (/data/adb/shark_scripts/)
- Slots: slot_1.sh .. slot_4.sh (must be owned by root:root and chmod 0700)
- Args passed by shark_rootd: $1 = 1 (ON) or 0 (OFF), $2 = active game package
- Per-game auto hooks (optional): on_start/<pkg>.sh and on_stop/<pkg>.sh (0700 root:root)
- Hard timeout: 10 seconds per execution.
SEOF_README
    chown 0:0 "${SHARK_SCRIPTS_DIR}/README.txt" 2>/dev/null
    chmod 0600 "${SHARK_SCRIPTS_DIR}/README.txt" 2>/dev/null
  fi

  for n in 1 2 3 4; do
    f="${SHARK_SCRIPTS_DIR}/slot_${n}.sh"
    if [ -f "$f" ] && [ ! -L "$f" ]; then
      chown 0:0 "$f" 2>/dev/null
      chmod 0700 "$f" 2>/dev/null
    fi
  done
  LAST_ERR="NONE"
  LAST_EVENT="SCRIPTS_INIT_OK"
  log_i "Initialized custom root script templates in ${SHARK_SCRIPTS_DIR}"
}

launch_script_async() {
  l_slot="$1"
  l_path="$2"
  l_state="$3"
  l_pkg="$4"
  (
    if command -v timeout >/dev/null 2>&1; then
      out_raw="$(timeout 10 /system/bin/sh "$l_path" "$l_state" "$l_pkg" 2>&1)"
    else
      out_raw="$(/system/bin/sh "$l_path" "$l_state" "$l_pkg" 2>&1)"
    fi
    rc=$?
    out_clean="$(printf '%s' "$out_raw" | tr '\r\n=|' '    ' | sed 's/  */ /g' | cut -c1-120)"
    ts_now="$(date +%s 2>/dev/null || echo 0)"
    printf '%s|%s|%s|%s\n' "$l_slot" "$rc" "$ts_now" "$out_clean" > "${SCRIPT_RESULT_FILE}.tmp" 2>/dev/null
    mv -f "${SCRIPT_RESULT_FILE}.tmp" "$SCRIPT_RESULT_FILE" 2>/dev/null
  ) &
}

run_custom_script() {
  r_slot="$1"
  r_state="$2"
  r_pkg="$3"
  case "$r_slot" in
    1|2|3|4) ;;
    *)
      LAST_ERR="INVALID_SCRIPT_SLOT"
      log_w "Rejected invalid RUN_SCRIPT slot: $r_slot"
      return 1
      ;;
  esac
  case "$r_state" in
    0|1) ;;
    *) r_state=1 ;;
  esac
  case "$r_pkg" in
    *[!a-zA-Z0-9._]*) r_pkg="" ;;
  esac

  target="${SHARK_SCRIPTS_DIR}/slot_${r_slot}.sh"
  if [ ! -f "$target" ] || [ -L "$target" ]; then
    LAST_ERR="SCRIPT_MISSING"
    LAST_EVENT="SCRIPT_MISSING_${r_slot}"
    log_w "Custom script slot ${r_slot} not found: ${target}"
    return 1
  fi
  if ! is_safe_root_script "$target"; then
    LAST_ERR="SCRIPT_UNSAFE_PERM"
    LAST_EVENT="SCRIPT_UNSAFE_${r_slot}"
    log_w "Rejected unsafe script permissions on ${target} (require root:root 0700)"
    return 1
  fi

  case "$r_slot" in
    1) SCRIPT_SLOT_1="$r_state" ;;
    2) SCRIPT_SLOT_2="$r_state" ;;
    3) SCRIPT_SLOT_3="$r_state" ;;
    4) SCRIPT_SLOT_4="$r_state" ;;
  esac
  LAST_ERR="NONE"
  LAST_EVENT="SCRIPT_RUN_${r_slot}"
  log_i "Executing custom script slot ${r_slot} (state=${r_state}, pkg=${r_pkg:-none})"
  launch_script_async "$r_slot" "$target" "$r_state" "$r_pkg"
  return 0
}

run_game_hook_script() {
  h_dir="$1"
  h_state="$2"
  h_pkg="$3"
  [ "$SCRIPT_HOOKS_ENABLED" -eq 1 ] || return 0
  [ -n "$h_pkg" ] || return 0
  case "$h_pkg" in
    *[!a-zA-Z0-9._]*) return 0 ;;
  esac
  h_path="${SHARK_SCRIPTS_DIR}/${h_dir}/${h_pkg}.sh"
  if is_safe_root_script "$h_path"; then
    log_i "Executing per-game hook ${h_dir}/${h_pkg}.sh (state=${h_state})"
    launch_script_async "0" "$h_path" "$h_state" "$h_pkg"
  fi
}

collect_script_result() {
  [ -f "$SCRIPT_RESULT_FILE" ] || return 1
  res_proc="${SCRIPT_RESULT_FILE}.proc"
  mv -f "$SCRIPT_RESULT_FILE" "$res_proc" 2>/dev/null || return 1
  res_line="$(head -n 1 "$res_proc" 2>/dev/null)"
  rm -f "$res_proc" 2>/dev/null
  [ -n "$res_line" ] || return 1
  SCRIPT_LAST_SLOT="$(printf '%s' "$res_line" | cut -d'|' -f1)"
  SCRIPT_LAST_RC="$(printf '%s' "$res_line" | cut -d'|' -f2)"
  SCRIPT_LAST_TS="$(printf '%s' "$res_line" | cut -d'|' -f3)"
  SCRIPT_LAST_OUT="$(printf '%s' "$res_line" | cut -d'|' -f4-)"
  LAST_ERR="NONE"
  LAST_EVENT="SCRIPT_${SCRIPT_LAST_SLOT}_RC_${SCRIPT_LAST_RC}"
  log_i "Custom script slot=${SCRIPT_LAST_SLOT} finished rc=${SCRIPT_LAST_RC}: ${SCRIPT_LAST_OUT}"
  return 0
}

# ==================== v2.3 Fase 15: Shark Nexus Graphics Engine (AFME Vulkan + GLES v0.5) ====================

AFME_ARMED_DIR="/data/misc/framefx/armed"
AFME_INSTALLED=0
AFME_VK_READY=0
AFME_GL_READY=0
AFME_ARMED=0
AFME_ACTIVE_PKG=""
AFME_PREARM_PKGS=""
AFME_FG=0
AFME_MULT=2
AFME_METHOD=0
AFME_INTERP=0
AFME_SGSR=0
AFME_AF=0
AFME_LOD="0.0"
AFME_GAME_VRS=0
AFME_HUD_MASK=1
AFME_ANTI_GHOST=1
AFME_VRS_FG=1
AFME_GPU_FLOOR=0
AFME_GPU_FLOOR_ACTIVE=0
AFME_GPU_FLOOR_MIN=""
AFME_FILTER_ON=0
AFME_FILTER_LIVE=0
AFME_FILTER_N=0
AFME_LUT=0
AFME_LUT_STRENGTH="0.85"
AFME_HUD_CLEAN=0
AFME_DEPTH_FX=0
AFME_DEPTH_STRENGTH="0.70"
AFME_DEPTH_PARAM="0.50"
AFME_LAPIS_STATE="off"
AFME_REAL_FPS=0
AFME_GEN_FPS=0
AFME_TOTAL_FPS=0

AFME_RESETPROP="/data/adb/ksu/bin/resetprop"
[ -x "$AFME_RESETPROP" ] || AFME_RESETPROP="$(command -v resetprop 2>/dev/null)"

afme_setprop() {
  k="$1"
  v="$2"
  if ! setprop "$k" "$v" 2>/dev/null; then
    [ -n "$AFME_RESETPROP" ] && "$AFME_RESETPROP" "$k" "$v" >/dev/null 2>&1
  fi
}

detect_afme_engine() {
  AFME_VK_READY=0
  AFME_GL_READY=0
  if [ -f /product/lib64/vulkan/libVkLayer_AFME.so ]; then
    AFME_VK_READY=1
  fi
  if [ -f /data/local/debug/gles/libAFME_layer.so ]; then
    AFME_GL_READY=1
  fi
  if [ "$AFME_VK_READY" -eq 1 ] || [ "$AFME_GL_READY" -eq 1 ]; then
    AFME_INSTALLED=1
  else
    AFME_INSTALLED=0
  fi
}

detect_display_hz() {
  case "$CURRENT_REFRESH" in
    60|90|120|144|165)
      echo "$CURRENT_REFRESH"
      return 0
      ;;
  esac
  # [SHARK-PATCH] v2.3.1-nexus (Fase 15B): HyperOS 4 / Android 17 uses renderFrameRate & secure user_refresh_rate (detects 144Hz on muyu!)
  hz_raw="$(dumpsys display 2>/dev/null | grep -m1 'renderFrameRate ' | sed -n 's/.*renderFrameRate \([0-9]*\).*/\1/p')"
  case "$hz_raw" in
    ''|*[!0-9]*)
      hz_raw="$(settings get secure user_refresh_rate 2>/dev/null | cut -d. -f1 | tr -d '\r\n')"
      ;;
  esac
  case "$hz_raw" in
    ''|*[!0-9]*)
      hz_raw="$(settings get secure miui_refresh_rate 2>/dev/null | cut -d. -f1 | tr -d '\r\n')"
      ;;
  esac
  case "$hz_raw" in
    ''|*[!0-9]*)
      hz_raw="$(dumpsys display 2>/dev/null | grep -m1 'mActiveMode=' | sed -n 's/.*fps=\([0-9]*\).*/\1/p')"
      ;;
  esac
  case "$hz_raw" in
    ''|*[!0-9]*)
      hz_raw="$(settings get system peak_refresh_rate 2>/dev/null | cut -d. -f1 | tr -d '\r\n')"
      ;;
  esac
  case "$hz_raw" in
    ''|*[!0-9]*) hz_raw="120" ;;
  esac
  if [ "$hz_raw" -lt 60 ] 2>/dev/null; then hz_raw=60; fi
  if [ "$hz_raw" -gt 240 ] 2>/dev/null; then hz_raw=120; fi
  echo "$hz_raw"
}

afme_apply_gpu_floor() {
  want="$1"
  if [ -z "$GPU_DEVFREQ_DIR" ]; then
    AFME_GPU_FLOOR_ACTIVE=0
    AFME_GPU_FLOOR_MIN=""
    return 0
  fi
  gdef="$(get_default_line "GPU")"
  [ -n "$gdef" ] || return 0
  gstock_min="$(echo "$gdef" | cut -d: -f1)"
  gstock_max="$(echo "$gdef" | cut -d: -f2)"
  if [ "$want" = "1" ]; then
    gavail_sorted="$(sort_freqs_asc "$(cat "$GPU_DEVFREQ_DIR/available_frequencies" 2>/dev/null)")"
    afme_floor="$(pick_freq_pct "$gavail_sorted" 60)"
    if [ -n "$afme_floor" ]; then
      AFME_GPU_FLOOR_MIN="$afme_floor"
      AFME_GPU_FLOOR_ACTIVE=1
      if [ "$GPU_TUNER_MODE" = "STANDARD" ] && [ "$CURRENT_PROFILE" = "BALANCED" ]; then
        write_gpu_limits "$afme_floor" "$gstock_max" "$gstock_min" "$gstock_max"
        log_i "AFME GPU devfreq floor enabled: min=${afme_floor}"
      fi
    fi
  else
    if [ "$AFME_GPU_FLOOR_ACTIVE" -eq 1 ]; then
      AFME_GPU_FLOOR_ACTIVE=0
      AFME_GPU_FLOOR_MIN=""
      if [ "$GPU_TUNER_MODE" = "STANDARD" ]; then
        if [ "$CURRENT_PROFILE" = "BALANCED" ]; then
          write_gpu_limits "$gstock_min" "$gstock_max" "$gstock_min" "$gstock_max"
        elif [ -n "$ACTIVE_GPU_MIN" ] && [ -n "$ACTIVE_GPU_MAX" ]; then
          write_gpu_limits "$ACTIVE_GPU_MIN" "$ACTIVE_GPU_MAX" "$gstock_min" "$gstock_max"
        fi
      fi
      log_i "AFME GPU devfreq floor restored"
    fi
  fi
}

afme_add_prearm_pkg() {
  add_p="$1"
  [ -n "$add_p" ] || return 0
  case ",${AFME_PREARM_PKGS}," in
    *",${add_p},"*) return 0 ;;
  esac
  if [ -z "$AFME_PREARM_PKGS" ]; then
    AFME_PREARM_PKGS="$add_p"
  else
    # Keep Android property value safely under 90 chars (newest first)
    cand="${add_p},${AFME_PREARM_PKGS}"
    if [ "${#cand}" -le 88 ]; then
      AFME_PREARM_PKGS="$cand"
    else
      AFME_PREARM_PKGS="$add_p"
    fi
  fi
}

afme_remove_prearm_pkg() {
  rem_p="$1"
  [ -n "$rem_p" ] || return 0
  new_list=""
  old_ifs="$IFS"
  IFS=','
  for item in $AFME_PREARM_PKGS; do
    [ -z "$item" ] && continue
    [ "$item" = "$rem_p" ] && continue
    new_list="${new_list}${new_list:+,}${item}"
  done
  IFS="$old_ifs"
  AFME_PREARM_PKGS="$new_list"
}

apply_afme_arm() {
  if [ "$#" -lt 9 ]; then
    LAST_ERR="INVALID_AFME_ARGS"
    log_w "Rejected AFME_ARM with $# args (need >= 9)"
    return 1
  fi
  a_pkg="$1"
  a_fg="$2"
  a_mult="$3"
  a_method="$4"
  a_interp="$5"
  a_sgsr="$6"
  a_af="$7"
  a_lod="$8"
  a_gvrs="$9"
  shift 9
  a_hud="${1:-1}"
  a_ghost="${2:-1}"
  a_vrsfg="${3:-1}"
  a_gfloor="${4:-0}"
  a_sess="${5:-1}"
  a_hudclean="${6:-0}"
  a_dfx="${7:-0}"
  a_dstr="${8:-0.70}"
  a_dpar="${9:-0.50}"

  case "$a_pkg" in
    ''|*[!a-zA-Z0-9._]*)
      LAST_ERR="INVALID_AFME_PKG"
      log_w "Rejected invalid AFME_ARM pkg: $a_pkg"
      return 1
      ;;
    *.*) ;;
    *)
      LAST_ERR="INVALID_AFME_PKG"
      return 1
      ;;
  esac

  case "$a_fg" in 0|1) ;; *) a_fg=1 ;; esac
  case "$a_mult" in 2|3|4) ;; *) a_mult=2 ;; esac
  case "$a_method" in 0|1|2) ;; *) a_method=0 ;; esac
  case "$a_interp" in 0|1) ;; *) a_interp=0 ;; esac
  case "$a_sgsr" in 0|1|2) ;; *) a_sgsr=0 ;; esac
  case "$a_af" in 0|2|4|8|16) ;; *) a_af=0 ;; esac
  case "$a_lod" in
    ''|*[!0-9.-]*|*.*.*|*--*|*-) a_lod="0.0" ;;
  esac
  case "$a_gvrs" in 0|1|2|3) ;; *) a_gvrs=0 ;; esac
  case "$a_hud" in 0|1) ;; *) a_hud=1 ;; esac
  case "$a_ghost" in 0|1) ;; *) a_ghost=1 ;; esac
  case "$a_vrsfg" in 0|1) ;; *) a_vrsfg=1 ;; esac
  case "$a_gfloor" in 0|1) ;; *) a_gfloor=0 ;; esac
  case "$a_sess" in 0|1) ;; *) a_sess=1 ;; esac
  case "$a_hudclean" in 0|1) ;; *) a_hudclean=0 ;; esac
  case "$a_dfx" in 0|1|2|3|4) ;; *) a_dfx=0 ;; esac
  case "$a_dstr" in ''|*[!0-9.]*|*.*.*) a_dstr="0.70" ;; esac
  case "$a_dpar" in ''|*[!0-9.]*|*.*.*) a_dpar="0.50" ;; esac

  detect_afme_engine
  if [ "$AFME_INSTALLED" -eq 0 ]; then
    LAST_ERR="AFME_NOT_INSTALLED"
    log_w "AFME_ARM skipped: Shark Nexus Graphics layers not present"
    return 1
  fi

  mkdir -p "$AFME_ARMED_DIR" 2>/dev/null
  chmod 0755 /data/misc/framefx "$AFME_ARMED_DIR" 2>/dev/null
  a_uid="$(resolve_pkg_uid "$a_pkg")"
  if [ -n "$a_uid" ]; then
    touch "${AFME_ARMED_DIR}/${a_uid}" 2>/dev/null
    chmod 0644 "${AFME_ARMED_DIR}/${a_uid}" 2>/dev/null
  fi

  afme_add_prearm_pkg "$a_pkg"
  app_prop="$a_pkg"
  if [ -n "$AFME_PREARM_PKGS" ]; then
    app_prop="$AFME_PREARM_PKGS"
  fi
  a_hz="$(detect_display_hz)"

  afme_setprop "persist.sys.afme.app" "$app_prop"
  afme_setprop "persist.sys.afme.fg" "$a_fg"
  afme_setprop "persist.sys.afme.multiplier" "$a_mult"
  afme_setprop "persist.sys.afme.method" "$a_method"
  afme_setprop "persist.sys.afme.interpolate" "$a_interp"
  afme_setprop "persist.sys.afme.display_hz" "$a_hz"
  afme_setprop "persist.sys.afme.hud_mask" "$a_hud"
  afme_setprop "persist.sys.afme.anti_ghost" "$a_ghost"
  afme_setprop "persist.sys.afme.vrs_fg" "$a_vrsfg"
  afme_setprop "persist.sys.afme.smooth_motion" "1"
  afme_setprop "persist.sys.afme.spacing" "1"
  afme_setprop "persist.sys.afme.limiter" "1"
  afme_setprop "persist.sys.sgsr.mode" "$a_sgsr"
  afme_setprop "persist.sys.afme.af" "$a_af"
  afme_setprop "persist.sys.afme.lod_bias" "$a_lod"
  afme_setprop "persist.sys.afme.game_vrs" "$a_gvrs"
  afme_setprop "persist.sys.afme.gl_unthrottle" "1"
  afme_setprop "persist.sys.afme.gl_private_ctx" "1"
  afme_setprop "persist.sys.afme.swap_interval" "-1"
  afme_setprop "persist.sys.afme.hud_clean" "$a_hudclean"
  afme_setprop "persist.sys.afme.depth_strength" "$a_dstr"
  afme_setprop "persist.sys.afme.depth_param" "$a_dpar"
  afme_setprop "persist.sys.afme.depth_fx" "$a_dfx"
  afme_setprop "persist.sys.afme.enable" "1"

  AFME_ARMED=1
  AFME_ACTIVE_PKG="$a_pkg"
  AFME_FG="$a_fg"
  AFME_MULT="$a_mult"
  AFME_METHOD="$a_method"
  AFME_INTERP="$a_interp"
  AFME_SGSR="$a_sgsr"
  AFME_AF="$a_af"
  AFME_LOD="$a_lod"
  AFME_GAME_VRS="$a_gvrs"
  AFME_HUD_MASK="$a_hud"
  AFME_ANTI_GHOST="$a_ghost"
  AFME_VRS_FG="$a_vrsfg"
  AFME_GPU_FLOOR="$a_gfloor"
  AFME_HUD_CLEAN="$a_hudclean"
  AFME_DEPTH_FX="$a_dfx"
  AFME_DEPTH_STRENGTH="$a_dstr"
  AFME_DEPTH_PARAM="$a_dpar"

  if [ "$a_sess" -eq 1 ] && [ "$a_gfloor" -eq 1 ] && [ "$a_fg" -eq 1 ]; then
    afme_apply_gpu_floor 1
  else
    afme_apply_gpu_floor 0
  fi

  LAST_ERR="NONE"
  LAST_EVENT="AFME_ARM_${a_pkg}"
  log_i "AFME armed pkg=${a_pkg} (uid=${a_uid:-?}, fg=${a_fg}, ${a_mult}x, method=${a_method}, interp=${a_interp}, sgsr=${a_sgsr}, af=${a_af}, lod=${a_lod}, gvrs=${a_gvrs}, dfx=${a_dfx}, hz=${a_hz}, floor=${a_gfloor}, sess=${a_sess})"
  return 0
}

apply_afme_unarm_pkg() {
  u_pkg="$1"
  case "$u_pkg" in
    ''|*[!a-zA-Z0-9._]*) return 1 ;;
  esac
  u_uid="$(resolve_pkg_uid "$u_pkg")"
  [ -n "$u_uid" ] && rm -f "${AFME_ARMED_DIR}/${u_uid}" 2>/dev/null
  afme_remove_prearm_pkg "$u_pkg"
  if [ -z "$AFME_PREARM_PKGS" ]; then
    apply_afme_disarm "ALL"
  else
    afme_setprop "persist.sys.afme.app" "$AFME_PREARM_PKGS"
    if [ "$AFME_ACTIVE_PKG" = "$u_pkg" ]; then
      afme_apply_gpu_floor 0
      AFME_ACTIVE_PKG=""
      AFME_REAL_FPS=0
      AFME_GEN_FPS=0
      AFME_TOTAL_FPS=0
    fi
    LAST_ERR="NONE"
    LAST_EVENT="AFME_UNARM_${u_pkg}"
    log_i "AFME unarmed pkg=${u_pkg} (remaining=${AFME_PREARM_PKGS})"
  fi
  return 0
}

apply_afme_disarm() {
  d_scope="${1:-SESSION}"
  afme_apply_gpu_floor 0
  afme_setprop "persist.sys.afme.filter.live" "0"
  AFME_FILTER_LIVE=0
  AFME_REAL_FPS=0
  AFME_GEN_FPS=0
  AFME_TOTAL_FPS=0

  if [ "$d_scope" = "ALL" ] || [ -z "$AFME_PREARM_PKGS" ]; then
    rm -f "${AFME_ARMED_DIR}"/* 2>/dev/null
    afme_setprop "persist.sys.afme.enable" "0"
    afme_setprop "persist.sys.afme.app" ""
    afme_setprop "persist.sys.afme.fg" "0"
    afme_setprop "persist.sys.afme.filter" "0"
    afme_setprop "persist.sys.afme.filter.n" "0"
    afme_setprop "persist.sys.sgsr.mode" "0"
    afme_setprop "persist.sys.afme.af" "0"
    afme_setprop "persist.sys.afme.lod_bias" "0.0"
    afme_setprop "persist.sys.afme.game_vrs" "0"
    afme_setprop "persist.sys.afme.lut" "0"
    afme_setprop "persist.sys.afme.hud_clean" "0"
    afme_setprop "persist.sys.afme.depth_fx" "0"
    AFME_ARMED=0
    AFME_ACTIVE_PKG=""
    AFME_PREARM_PKGS=""
    AFME_FG=0
    AFME_FILTER_ON=0
    AFME_FILTER_N=0
    AFME_LUT=0
    AFME_HUD_CLEAN=0
    AFME_DEPTH_FX=0
    AFME_LAPIS_STATE="off"
    LAST_ERR="NONE"
    LAST_EVENT="AFME_DISARM_ALL"
    log_i "AFME completely disarmed (scope=${d_scope})"
  else
    LAST_ERR="NONE"
    LAST_EVENT="AFME_SESSION_IDLE"
    log_i "AFME session idle (GPU floor restored, prearmed=${AFME_PREARM_PKGS})"
  fi
}

apply_afme_live() {
  lk="$1"
  lv="$2"
  case "$lk" in
    fg)
      case "$lv" in 0|1) ;; *) return 1 ;; esac
      afme_setprop "persist.sys.afme.fg" "$lv"
      AFME_FG="$lv"
      if [ "$lv" -eq 0 ]; then afme_apply_gpu_floor 0; elif [ "$AFME_GPU_FLOOR" -eq 1 ]; then afme_apply_gpu_floor 1; fi
      ;;
    multiplier)
      case "$lv" in 2|3|4) ;; *) return 1 ;; esac
      afme_setprop "persist.sys.afme.multiplier" "$lv"
      AFME_MULT="$lv"
      ;;
    method)
      case "$lv" in 0|1|2) ;; *) return 1 ;; esac
      afme_setprop "persist.sys.afme.method" "$lv"
      AFME_METHOD="$lv"
      ;;
    interpolate)
      case "$lv" in 0|1) ;; *) return 1 ;; esac
      afme_setprop "persist.sys.afme.interpolate" "$lv"
      AFME_INTERP="$lv"
      ;;
    hud_mask)
      case "$lv" in 0|1) ;; *) return 1 ;; esac
      afme_setprop "persist.sys.afme.hud_mask" "$lv"
      AFME_HUD_MASK="$lv"
      ;;
    hud_clean)
      case "$lv" in 0|1) ;; *) return 1 ;; esac
      afme_setprop "persist.sys.afme.hud_clean" "$lv"
      AFME_HUD_CLEAN="$lv"
      ;;
    anti_ghost)
      case "$lv" in 0|1) ;; *) return 1 ;; esac
      afme_setprop "persist.sys.afme.anti_ghost" "$lv"
      AFME_ANTI_GHOST="$lv"
      ;;
    vrs_fg)
      case "$lv" in 0|1) ;; *) return 1 ;; esac
      afme_setprop "persist.sys.afme.vrs_fg" "$lv"
      AFME_VRS_FG="$lv"
      ;;
    sgsr|sgsr_mode)
      case "$lv" in 0|1|2) ;; *) return 1 ;; esac
      afme_setprop "persist.sys.sgsr.mode" "$lv"
      AFME_SGSR="$lv"
      ;;
    depth_fx)
      case "$lv" in 0|1|2|3|4) ;; *) return 1 ;; esac
      afme_setprop "persist.sys.afme.depth_fx" "$lv"
      AFME_DEPTH_FX="$lv"
      ;;
    depth_strength)
      case "$lv" in ''|*[!0-9.]*|*.*.*) return 1 ;; esac
      afme_setprop "persist.sys.afme.depth_strength" "$lv"
      AFME_DEPTH_STRENGTH="$lv"
      ;;
    depth_param)
      case "$lv" in ''|*[!0-9.]*|*.*.*) return 1 ;; esac
      afme_setprop "persist.sys.afme.depth_param" "$lv"
      AFME_DEPTH_PARAM="$lv"
      ;;
    af)
      case "$lv" in 0|2|4|8|16) ;; *) return 1 ;; esac
      afme_setprop "persist.sys.afme.af" "$lv"
      AFME_AF="$lv"
      ;;
    lod_bias)
      case "$lv" in ''|*[!0-9.-]*|*.*.*|*--*|*-) return 1 ;; esac
      afme_setprop "persist.sys.afme.lod_bias" "$lv"
      AFME_LOD="$lv"
      ;;
    game_vrs)
      case "$lv" in 0|1|2|3) ;; *) return 1 ;; esac
      afme_setprop "persist.sys.afme.game_vrs" "$lv"
      AFME_GAME_VRS="$lv"
      ;;
    gpu_floor)
      case "$lv" in 0|1) ;; *) return 1 ;; esac
      AFME_GPU_FLOOR="$lv"
      if [ "$lv" -eq 1 ] && [ "$AFME_FG" -eq 1 ] && [ "$BYPASS_GAME_ACTIVE" -eq 1 ]; then
        afme_apply_gpu_floor 1
      else
        afme_apply_gpu_floor 0
      fi
      ;;
    *)
      LAST_ERR="INVALID_AFME_KEY"
      return 1
      ;;
  esac
  LAST_ERR="NONE"
  LAST_EVENT="AFME_LIVE_${lk}"
  return 0
}

apply_afme_filter_slot() {
  f_idx="$1"
  f_csv="$2"
  case "$f_idx" in
    0|1|2|3|4|5|6|7) ;;
    *) LAST_ERR="INVALID_FILTER_SLOT"; return 1 ;;
  esac
  case "$f_csv" in
    ''|*[!0-9.,-]*) LAST_ERR="INVALID_FILTER_CSV"; return 1 ;;
  esac
  if [ "${#f_csv}" -gt 72 ]; then
    LAST_ERR="INVALID_FILTER_CSV"
    return 1
  fi
  afme_setprop "persist.sys.afme.filter.s${f_idx}" "$f_csv"
  LAST_ERR="NONE"
  return 0
}

apply_afme_filter_apply() {
  f_en="$1"
  f_n="$2"
  case "$f_en" in 0|1) ;; *) f_en=0 ;; esac
  case "$f_n" in 0|1|2|3|4|5|6|7|8) ;; *) f_n=0 ;; esac
  afme_setprop "persist.sys.afme.filter.n" "$f_n"
  afme_setprop "persist.sys.afme.filter" "$f_en"
  AFME_FILTER_ON="$f_en"
  AFME_FILTER_N="$f_n"
  LAST_ERR="NONE"
  LAST_EVENT="AFME_FILTER_${f_en}_${f_n}"
  return 0
}

apply_afme_filter_live() {
  fl="$1"
  case "$fl" in 0|1) ;; *) fl=0 ;; esac
  afme_setprop "persist.sys.afme.filter.live" "$fl"
  AFME_FILTER_LIVE="$fl"
  LAST_ERR="NONE"
  return 0
}

# [SHARK-PATCH] v2.4-nexus (Fase 16A): 3D LUT (.cube + 4 built-in presets) live dispatch
apply_afme_lut() {
  l_mode="$1"
  l_str="${2:-0.85}"
  case "$l_mode" in 0|1|2|3|4|5) ;; *) l_mode=0 ;; esac
  case "$l_str" in
    ''|*[!0-9.]*|*.*.*) l_str="0.85" ;;
  esac
  if [ "$l_mode" -eq 5 ]; then
    mkdir -p /data/misc/framefx/luts 2>/dev/null
    chmod 0755 /data/misc/framefx /data/misc/framefx/luts 2>/dev/null
    src_cube=""
    for d in /sdcard/SharkNexus/LUTs /storage/emulated/0/SharkNexus/LUTs /data/adb/shark_luts; do
      if [ -d "$d" ]; then
        cand="$(ls -t "$d"/*.cube 2>/dev/null | head -n 1)"
        if [ -n "$cand" ] && [ -f "$cand" ]; then
          src_cube="$cand"
          break
        fi
      fi
    done
    if [ -n "$src_cube" ]; then
      cp -f "$src_cube" /data/misc/framefx/luts/active.cube 2>/dev/null
      chmod 0644 /data/misc/framefx/luts/active.cube 2>/dev/null
      chcon u:object_r:system_data_file:s0 /data/misc/framefx/luts/active.cube 2>/dev/null
      afme_setprop "persist.sys.afme.lut_path" "/data/misc/framefx/luts/active.cube"
      log_i "AFME custom .cube LUT staged from ${src_cube}"
    else
      log_w "AFME custom .cube LUT requested but none found in /sdcard/SharkNexus/LUTs or /data/adb/shark_luts"
    fi
  fi
  afme_setprop "persist.sys.afme.lut_strength" "$l_str"
  afme_setprop "persist.sys.afme.lut" "$l_mode"
  AFME_LUT="$l_mode"
  AFME_LUT_STRENGTH="$l_str"
  LAST_ERR="NONE"
  LAST_EVENT="AFME_LUT_${l_mode}"
  return 0
}

# [SHARK-PATCH] v2.5-nexus (Fase 16C / v0.8): Depth-Aware Kelir 3D FX (1=AO, 2=Fog, 3=Bokeh DoF, 4=Outlines)
apply_afme_depth_fx() {
  d_mode="$1"
  d_str="${2:-0.70}"
  d_par="${3:-0.50}"
  case "$d_mode" in 0|1|2|3|4) ;; *) d_mode=0 ;; esac
  case "$d_str" in ''|*[!0-9.]*|*.*.*) d_str="0.70" ;; esac
  case "$d_par" in ''|*[!0-9.]*|*.*.*) d_par="0.50" ;; esac
  afme_setprop "persist.sys.afme.depth_strength" "$d_str"
  afme_setprop "persist.sys.afme.depth_param" "$d_par"
  afme_setprop "persist.sys.afme.depth_fx" "$d_mode"
  AFME_DEPTH_FX="$d_mode"
  AFME_DEPTH_STRENGTH="$d_str"
  AFME_DEPTH_PARAM="$d_par"
  LAST_ERR="NONE"
  LAST_EVENT="AFME_DEPTH_FX_${d_mode}"
  return 0
}

read_afme_stats() {
  if [ "$AFME_ARMED" -ne 1 ] || ! is_screen_on; then
    AFME_REAL_FPS=0
    AFME_GEN_FPS=0
    AFME_TOTAL_FPS=0
    AFME_LAPIS_STATE="off"
    return 0
  fi
  if [ -n "$AFME_ACTIVE_PKG" ] && ! pidof "$AFME_ACTIVE_PKG" >/dev/null 2>&1; then
    AFME_REAL_FPS=0
    AFME_GEN_FPS=0
    AFME_TOTAL_FPS=0
    AFME_LAPIS_STATE="off"
    return 0
  fi
  # [SHARK-PATCH] v2.5-nexus (Fase 16C): Filter full ring buffer by tag AFME:I + parse optional lapis=depth|scene|search
  stat_line="$(logcat -d -s AFME:I 2>/dev/null | grep 'AFME-STATS' | tail -n 1)"
  if [ -n "$stat_line" ]; then
    r_v="$(printf '%s\n' "$stat_line" | sed -n 's/.*real=\([0-9]*\).*/\1/p')"
    g_v="$(printf '%s\n' "$stat_line" | sed -n 's/.*gen=\([0-9]*\).*/\1/p')"
    t_v="$(printf '%s\n' "$stat_line" | sed -n 's/.*total=\([0-9]*\).*/\1/p')"
    l_v="$(printf '%s\n' "$stat_line" | sed -n 's/.*lapis=\([a-z]*\).*/\1/p')"
    case "$r_v" in ''|*[!0-9]*) r_v=0 ;; esac
    case "$g_v" in ''|*[!0-9]*) g_v=0 ;; esac
    case "$t_v" in ''|*[!0-9]*) t_v=0 ;; esac
    case "$l_v" in depth|scene|search) ;; *) l_v="off" ;; esac
    AFME_REAL_FPS="$r_v"
    AFME_GEN_FPS="$g_v"
    AFME_TOTAL_FPS="$t_v"
    AFME_LAPIS_STATE="$l_v"
  else
    AFME_REAL_FPS=0
    AFME_GEN_FPS=0
    AFME_TOTAL_FPS=0
    AFME_LAPIS_STATE="off"
  fi
}

restore_all() {
  reason="$1"
  force_charging_enabled
  BYPASS_PAUSED_FOR_FLOOR=0
  BYPASS_AUTO_THERMAL_ON=0
  BYPASS_GAME_ACTIVE=0
  if [ "$GPU_TUNER_MODE" != "STANDARD" ]; then
    apply_gpu_tuner "STANDARD"
  fi
  apply_game_profile "BALANCED"
  if [ "$CURRENT_REFRESH" != "AUTO" ]; then
    restore_refresh_rate
  fi
  if [ "$COLOR_MODE" != "OFF" ]; then
    COLOR_MODE="OFF"
    COLOR_PKG=""
    COLOR_MATRIX=""
    service call SurfaceFlinger 31106 s16 "" i32 0 i32 0 >/dev/null 2>&1
    if [ "$HUNT_ACTIVE" = "OFF" ] || [ "$HUNT_AUTO_EXIT" -eq 1 ] || [ "$reason" != "RESET_ALL" ]; then
      service call SurfaceFlinger 1015 i32 0 >/dev/null 2>&1
    fi
  fi
  if [ "$HUNT_ACTIVE" != "OFF" ]; then
    if [ "$HUNT_AUTO_EXIT" -eq 1 ] || [ "$reason" != "RESET_ALL" ]; then
      apply_hunt_mode "OFF"
    else
      log_i "Hunt Mode kept active on exit (hunt_auto_exit=0)"
    fi
  fi
  if [ "$TOUCH_GAME_ACTIVE" -eq 1 ]; then
    apply_touch_reset
  fi
  if [ "$EDGE_GUARD_ACTIVE" -eq 1 ]; then
    apply_edge_guard "OFF"
  fi
  if [ "$DISP_WM_OVERRIDDEN" -eq 1 ]; then
    apply_disp_reset "DISP_RESET_${reason:-EXIT}"
  fi
  if [ "$NET_LOW_LATENCY_ACTIVE" -eq 1 ]; then
    apply_net_low_latency "OFF"
  fi
  if [ "$NET_GAME_PRIO_ACTIVE" -eq 1 ]; then
    apply_net_game_prio "OFF"
  fi
  if [ "$NET_BG_LIMIT_ACTIVE" -eq 1 ]; then
    apply_net_bg_limit "OFF"
  fi
  # [SHARK-PATCH] v2.3-nexus (Fase 15): Safe AFME Graphics Engine teardown (full disarm on daemon stop/dock death; release GPU floor on exit/screen-off)
  if [ "$reason" = "DAEMON_STOP" ] || [ "$reason" = "AUTO_OFF_DOCK_DEAD" ]; then
    apply_afme_disarm "ALL"
  elif [ "$AFME_ARMED" -eq 1 ] || [ "$AFME_GPU_FLOOR_ACTIVE" -eq 1 ]; then
    apply_afme_disarm "SESSION"
  fi
  # [SHARK-PATCH] v2.0-phase9a: Wireless ADB persists across game switches; close only on DAEMON_STOP or policy triggers
  if [ "$ADB_WIFI_ACTIVE" -eq 1 ] && [ "$reason" = "DAEMON_STOP" ]; then
    apply_adb_wifi_off "ADB_WIFI_DAEMON_STOP"
  fi
  LAST_EVENT="${reason:-RESET_ALL}"
  log_i "Full hardware reset completed (reason=${LAST_EVENT})"
}

# ==================== IPC Seguro e Backup Mirror ====================

APP_UID=""
APP_GID=""

ensure_ipc_dir() {
  [ -d "$APP_DIR" ] || return 1
  owner="$(stat -c '%u:%g' "$APP_DIR" 2>/dev/null)"
  [ -z "$owner" ] && return 1
  APP_UID="$(echo "$owner" | cut -d: -f1)"
  APP_GID="$(echo "$owner" | cut -d: -f2)"
  if [ ! -d "$IPC_DIR" ]; then
    mkdir -p "$IPC_DIR" 2>/dev/null
    chown "${APP_UID}:${APP_GID}" "$IPC_DIR" 2>/dev/null
    chmod 0771 "$IPC_DIR" 2>/dev/null
    chcon --reference="$APP_DIR" "$IPC_DIR" 2>/dev/null
  fi
  return 0
}

sync_backup_to_root() {
  if [ -f "$APP_BACKUP_FILE" ]; then
    cp -f "$APP_BACKUP_FILE" "${ROOT_BACKUP_FILE}.tmp" 2>/dev/null && \
      chmod 0600 "${ROOT_BACKUP_FILE}.tmp" 2>/dev/null && \
      mv -f "${ROOT_BACKUP_FILE}.tmp" "$ROOT_BACKUP_FILE" 2>/dev/null
    LAST_EVENT="BACKUP_SYNCED"
    log_i "Backup mirrored to ${ROOT_BACKUP_FILE}"
  fi
}

restore_backup_to_app() {
  ensure_ipc_dir || return
  if [ -f "$ROOT_BACKUP_FILE" ] && [ ! -f "$APP_BACKUP_FILE" ]; then
    if cp -f "$ROOT_BACKUP_FILE" "${APP_BACKUP_FILE}.tmp" 2>/dev/null; then
      chown "${APP_UID}:${APP_GID}" "${APP_BACKUP_FILE}.tmp" 2>/dev/null
      chmod 0644 "${APP_BACKUP_FILE}.tmp" 2>/dev/null
      chcon --reference="$IPC_DIR" "${APP_BACKUP_FILE}.tmp" 2>/dev/null || true
      mv -f "${APP_BACKUP_FILE}.tmp" "$APP_BACKUP_FILE" 2>/dev/null
    fi
    LAST_EVENT="BACKUP_RESTORED"
    log_i "Backup restored from ${ROOT_BACKUP_FILE} to GameDock"
  fi
}

publish_state() {
  ensure_ipc_dir || return
  supported=0
  [ -n "$BYPASS_NODE" ] && supported=1
  charger=0
  is_charger_online && charger=1
  cap="$(get_battery_capacity)"
  cur_ma="$(get_battery_current_ma)"
  temp_c="$(get_battery_temp_c)"
  bnode_val="-1"
  [ -n "$BYPASS_NODE" ] && bnode_val="$(cat "$BYPASS_NODE" 2>/dev/null)"
  if [ "$BYPASS_MODE" = "enable_node" ] && [ "$bnode_val" = "0" ]; then
    BYPASS_ACTIVE=1
  elif [ "$BYPASS_MODE" = "suspend_node" ] && [ "$bnode_val" = "1" ]; then
    BYPASS_ACTIVE=1
  elif [ "$BYPASS_MODE" = "suspend_fallback" ] && [ "$bnode_val" = "1" ]; then
    BYPASS_ACTIVE=1
  else
    BYPASS_ACTIVE=0
  fi

  # [SHARK-PATCH] v1.9-overhaul: Live per-cluster current clocks, cluster map, GPU model/clock & battery voltage for System Info Dashboard
  cpu0_min="$(cat /sys/devices/system/cpu/cpufreq/policy0/scaling_min_freq 2>/dev/null)"
  cpu0_max="$(cat /sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq 2>/dev/null)"
  cpu0_cur="$(cat /sys/devices/system/cpu/cpufreq/policy0/scaling_cur_freq 2>/dev/null)"
  cpu4_min=""; cpu4_max=""; cpu4_cur=""
  for mp in policy4 policy3 policy2; do
    if [ -r "/sys/devices/system/cpu/cpufreq/${mp}/scaling_min_freq" ]; then
      cpu4_min="$(cat "/sys/devices/system/cpu/cpufreq/${mp}/scaling_min_freq" 2>/dev/null)"
      cpu4_max="$(cat "/sys/devices/system/cpu/cpufreq/${mp}/scaling_max_freq" 2>/dev/null)"
      cpu4_cur="$(cat "/sys/devices/system/cpu/cpufreq/${mp}/scaling_cur_freq" 2>/dev/null)"
      break
    fi
  done
  cpu7_min=""; cpu7_max=""; cpu7_cur=""
  for pp in policy7 policy6 policy4; do
    if [ -r "/sys/devices/system/cpu/cpufreq/${pp}/scaling_min_freq" ]; then
      cpu7_min="$(cat "/sys/devices/system/cpu/cpufreq/${pp}/scaling_min_freq" 2>/dev/null)"
      cpu7_max="$(cat "/sys/devices/system/cpu/cpufreq/${pp}/scaling_max_freq" 2>/dev/null)"
      cpu7_cur="$(cat "/sys/devices/system/cpu/cpufreq/${pp}/scaling_cur_freq" 2>/dev/null)"
      break
    fi
  done
  cpu_clusters=""
  for pol in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -d "$pol" ] || continue
    pn="$(basename "$pol")"
    rc="$(cat "$pol/related_cpus" 2>/dev/null | tr ' ' ',')"
    cc="$(cat "$pol/scaling_cur_freq" 2>/dev/null)"
    cm="$(cat "$pol/cpuinfo_max_freq" 2>/dev/null)"
    [ -z "$cm" ] && cm="$(cat "$pol/scaling_max_freq" 2>/dev/null)"
    [ -n "$cc" ] && cpu_clusters="${cpu_clusters}${cpu_clusters:+|}${pn}:${rc}:${cc}:${cm:-0}"
  done
  gpu_min="$(cat "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null)"
  gpu_max="$(cat "$GPU_DEVFREQ_DIR/max_freq" 2>/dev/null)"
  gpu_cur="$(cat "$GPU_DEVFREQ_DIR/cur_freq" 2>/dev/null)"
  [ -z "$gpu_cur" ] && [ -r "/sys/class/kgsl/kgsl-3d0/clock_mhz" ] && gpu_cur="$(( $(cat /sys/class/kgsl/kgsl-3d0/clock_mhz 2>/dev/null || echo 0) * 1000000 ))"
  gpu_model="$(cat /sys/class/kgsl/kgsl-3d0/gpu_model 2>/dev/null | tr -d '\r\n')"
  bat_volt_raw="$(cat /sys/class/power_supply/battery/voltage_now 2>/dev/null)"
  bat_volt_mv="0"
  case "$bat_volt_raw" in
    ''|*[!0-9]*) bat_volt_mv="0" ;;
    *)
      if [ "$bat_volt_raw" -ge 100000 ] 2>/dev/null; then
        bat_volt_mv="$((bat_volt_raw / 1000))"
      else
        bat_volt_mv="$bat_volt_raw"
      fi
      ;;
  esac
  bat_status="$(cat /sys/class/power_supply/battery/status 2>/dev/null | tr -d '\r\n')"
  live_fps="$(read_live_fps)"
  live_gpu_busy="$(read_live_gpu_busy)"
  update_live_cpu_load
  if is_screen_on; then
    ADB_WIFI_IP="$(detect_wlan_ip)"
  fi
  script_slots_present="$(scan_script_slots)"
  read_afme_stats
  now_s="$(date +%s 2>/dev/null)"

  cat > "$STATE_TMP" <<EOF
daemon_ver=2.3.0
module_ver=${MODULE_VER:-v2.5-nexus}
stream_live=${STREAM_LIVE_ACTIVE:-0}
daemon_pid=$$
updated_ts=${now_s:-0}
bypass_supported=${supported}
bypass_mode=${BYPASS_MODE:-none}
bypass_active=${BYPASS_ACTIVE}
bypass_paused=${BYPASS_PAUSED_FOR_FLOOR}
bypass_floor=${BYPASS_FLOOR_PCT}
bypass_thermal=${BYPASS_THERMAL_C}
bypass_node=${BYPASS_NODE}
bypass_raw=${bnode_val}
charger_online=${charger}
battery_cap=${cap}
battery_current_ma=${cur_ma}
battery_temp_c=${temp_c}
battery_volt_mv=${bat_volt_mv}
battery_status=${bat_status:-Unknown}
gpu_vendor=${GPU_VENDOR}
gpu_model=${gpu_model}
profile=${CURRENT_PROFILE}
refresh_rate=${CURRENT_REFRESH}
disp_phys_w=${PHYS_W:-0}
disp_phys_h=${PHYS_H:-0}
disp_phys_dpi=${PHYS_DPI:-0}
disp_is_tablet=${PHYS_IS_TABLET}
disp_mode=${DISP_MODE}
disp_scale=${DISP_SCALE}
disp_cur_w=${DISP_CUR_W:-0}
disp_cur_h=${DISP_CUR_H:-0}
disp_cur_dpi=${DISP_CUR_DPI:-0}
disp_wm_overridden=${DISP_WM_OVERRIDDEN}
hunt_mode=${HUNT_ACTIVE}
hunt_intensity=${HUNT_INTENSITY}
hunt_auto_exit=${HUNT_AUTO_EXIT}
color_mode=${COLOR_MODE}
gpu_tuner=${GPU_TUNER_MODE}
touch_game_mode=${TOUCH_GAME_ACTIVE}
edge_guard_active=${EDGE_GUARD_ACTIVE}
net_low_latency=${NET_LOW_LATENCY_ACTIVE}
net_game_prio=${NET_GAME_PRIO_ACTIVE}
net_bg_limit=${NET_BG_LIMIT_ACTIVE}
adb_wifi_active=${ADB_WIFI_ACTIVE}
adb_wifi_port=${ADB_WIFI_PORT}
adb_wifi_ip=${ADB_WIFI_IP}
adb_wifi_policy=${ADB_WIFI_POLICY}
script_slots_present=${script_slots_present}
script_slot_states=${SCRIPT_SLOT_1},${SCRIPT_SLOT_2},${SCRIPT_SLOT_3},${SCRIPT_SLOT_4}
script_hooks_enabled=${SCRIPT_HOOKS_ENABLED}
script_last_slot=${SCRIPT_LAST_SLOT}
script_last_rc=${SCRIPT_LAST_RC}
script_last_out=${SCRIPT_LAST_OUT}
script_last_ts=${SCRIPT_LAST_TS}
cpu0_min=${cpu0_min:-0}
cpu0_max=${cpu0_max:-0}
cpu0_cur=${cpu0_cur:-0}
cpu4_min=${cpu4_min:-0}
cpu4_max=${cpu4_max:-0}
cpu4_cur=${cpu4_cur:-0}
cpu7_min=${cpu7_min:-0}
cpu7_max=${cpu7_max:-0}
cpu7_cur=${cpu7_cur:-0}
cpu_clusters=${cpu_clusters}
gpu_min=${gpu_min:-0}
gpu_max=${gpu_max:-0}
gpu_cur=${gpu_cur:-0}
live_fps=${live_fps:-0}
live_gpu_busy=${live_gpu_busy:--1}
live_cpu_load=${LIVE_CPU_LOAD:--1}
afme_installed=${AFME_INSTALLED:-0}
afme_vk_ready=${AFME_VK_READY:-0}
afme_gl_ready=${AFME_GL_READY:-0}
afme_armed=${AFME_ARMED:-0}
afme_pkg=${AFME_ACTIVE_PKG}
afme_fg=${AFME_FG:-0}
afme_mult=${AFME_MULT:-2}
afme_method=${AFME_METHOD:-0}
afme_interp=${AFME_INTERP:-0}
afme_sgsr=${AFME_SGSR:-0}
afme_af=${AFME_AF:-0}
afme_lod=${AFME_LOD:-0.0}
afme_game_vrs=${AFME_GAME_VRS:-0}
afme_gpu_floor=${AFME_GPU_FLOOR_ACTIVE:-0}
afme_filter_on=${AFME_FILTER_ON:-0}
afme_filter_n=${AFME_FILTER_N:-0}
afme_lut=${AFME_LUT:-0}
afme_lut_strength=${AFME_LUT_STRENGTH:-0.85}
afme_hud_clean=${AFME_HUD_CLEAN:-0}
afme_depth_fx=${AFME_DEPTH_FX:-0}
afme_depth_strength=${AFME_DEPTH_STRENGTH:-0.70}
afme_depth_param=${AFME_DEPTH_PARAM:-0.50}
afme_lapis_state=${AFME_LAPIS_STATE:-off}
afme_real_fps=${AFME_REAL_FPS:-0}
afme_gen_fps=${AFME_GEN_FPS:-0}
afme_total_fps=${AFME_TOTAL_FPS:-0}
last_err=${LAST_ERR}
last_event=${LAST_EVENT}
EOF
  chown "${APP_UID}:${APP_GID}" "$STATE_TMP" 2>/dev/null
  chmod 0644 "$STATE_TMP" 2>/dev/null
  chcon --reference="$IPC_DIR" "$STATE_TMP" 2>/dev/null
  mv -f "$STATE_TMP" "$STATE_FILE" 2>/dev/null

  # [SHARK-PATCH] v1.6-core: Mirror live telemetry (CPU Load / FPS) to Performance Compass when running
  if [ -d "$PERF_DIR" ] && pidof "$PERF_PKG" >/dev/null 2>&1; then
    perf_ug="$(stat -c '%u:%g' "$PERF_DIR" 2>/dev/null)"
    perf_ctx="$(stat -c '%C' "$PERF_DIR" 2>/dev/null)"
    if [ -n "$perf_ug" ]; then
      if [ ! -d "$PERF_IPC_DIR" ]; then
        mkdir -p "$PERF_IPC_DIR" 2>/dev/null
        chown "$perf_ug" "$PERF_IPC_DIR" 2>/dev/null
        chmod 0755 "$PERF_IPC_DIR" 2>/dev/null
        [ -n "$perf_ctx" ] && chcon "$perf_ctx" "$PERF_IPC_DIR" 2>/dev/null || true
      fi
      if cp -f "$STATE_FILE" "$PERF_STATE_TMP" 2>/dev/null; then
        chown "$perf_ug" "$PERF_STATE_TMP" 2>/dev/null
        chmod 0644 "$PERF_STATE_TMP" 2>/dev/null
        [ -n "$perf_ctx" ] && chcon "$perf_ctx" "$PERF_STATE_TMP" 2>/dev/null || true
        mv -f "$PERF_STATE_TMP" "$PERF_STATE_FILE" 2>/dev/null
      fi
    fi
  fi

  # [SHARK-PATCH] v2.0-phase9a: Always mirror live hardware telemetry to Shark Space Home (eliminates cold-start stale state)
  if [ -d "$LAUNCHER_DIR" ]; then
    lnch_ug="$(stat -c '%u:%g' "$LAUNCHER_DIR" 2>/dev/null)"
    lnch_ctx="$(stat -c '%C' "$LAUNCHER_DIR" 2>/dev/null)"
    if [ -n "$lnch_ug" ]; then
      if [ ! -d "$LAUNCHER_IPC_DIR" ]; then
        mkdir -p "$LAUNCHER_IPC_DIR" 2>/dev/null
        chown "$lnch_ug" "$LAUNCHER_IPC_DIR" 2>/dev/null
        chmod 0755 "$LAUNCHER_IPC_DIR" 2>/dev/null
        [ -n "$lnch_ctx" ] && chcon "$lnch_ctx" "$LAUNCHER_IPC_DIR" 2>/dev/null || true
      fi
      if cp -f "$STATE_FILE" "$LAUNCHER_STATE_TMP" 2>/dev/null; then
        chown "$lnch_ug" "$LAUNCHER_STATE_TMP" 2>/dev/null
        chmod 0644 "$LAUNCHER_STATE_TMP" 2>/dev/null
        [ -n "$lnch_ctx" ] && chcon "$lnch_ctx" "$LAUNCHER_STATE_TMP" 2>/dev/null || true
        mv -f "$LAUNCHER_STATE_TMP" "$LAUNCHER_STATE_FILE" 2>/dev/null
      fi
    fi
  fi

  # [SHARK-PATCH] v2.1-nexus: Mirror live telemetry (Wireless ADB IP/state/policy) to BlackSharkStream add-on
  if [ -d "$STREAM_DIR" ]; then
    str_ug="$(stat -c '%u:%g' "$STREAM_DIR" 2>/dev/null)"
    str_ctx="$(stat -c '%C' "$STREAM_DIR" 2>/dev/null)"
    if [ -n "$str_ug" ]; then
      if [ ! -d "$STREAM_IPC_DIR" ]; then
        mkdir -p "$STREAM_IPC_DIR" 2>/dev/null
        chown "$str_ug" "$STREAM_IPC_DIR" 2>/dev/null
        chmod 0755 "$STREAM_IPC_DIR" 2>/dev/null
        [ -n "$str_ctx" ] && chcon "$str_ctx" "$STREAM_IPC_DIR" 2>/dev/null || true
      fi
      if cp -f "$STATE_FILE" "$STREAM_STATE_TMP" 2>/dev/null; then
        chown "$str_ug" "$STREAM_STATE_TMP" 2>/dev/null
        chmod 0644 "$STREAM_STATE_TMP" 2>/dev/null
        [ -n "$str_ctx" ] && chcon "$str_ctx" "$STREAM_STATE_TMP" 2>/dev/null || true
        mv -f "$STREAM_STATE_TMP" "$STREAM_STATE_FILE" 2>/dev/null
      fi
    fi
  fi
}

process_one_command_file() {
  src_file="$1"
  [ -f "$src_file" ] || return 1
  proc_file="${src_file}.proc"
  mv -f "$src_file" "$proc_file" 2>/dev/null || return 1
  processed=0
  while IFS= read -r raw_line || [ -n "$raw_line" ]; do
    cmd_line="$(echo "$raw_line" | tr -d '\r\n')"
    [ -z "$cmd_line" ] && continue
    processed=1
    # Allowlist estrita (nunca executa eval ou comandos arbitrarios)
    case "$cmd_line" in
      BYPASS_ON)
        enable_bypass_charging
        ;;
      BYPASS_OFF)
        disable_bypass_charging "BYPASS_OFF"
        ;;
      BYPASS_FLOOR\ *)
        b_floor="$(echo "$cmd_line" | cut -d' ' -f2)"
        apply_bypass_floor "$b_floor"
        ;;
      BYPASS_THERMAL\ *)
        b_therm="$(echo "$cmd_line" | cut -d' ' -f2)"
        apply_bypass_thermal "$b_therm"
        ;;
      GAME_SESSION\ *)
        g_sess="$(echo "$cmd_line" | cut -d' ' -f2)"
        g_pkg="$(echo "$cmd_line" | cut -d' ' -f3)"
        case "$g_pkg" in
          *[!a-zA-Z0-9._]*) g_pkg="" ;;
        esac
        case "$g_sess" in
          1|ON)
            BYPASS_GAME_ACTIVE=1
            ACTIVE_GAME_PKG="$g_pkg"
            run_game_hook_script "on_start" "1" "$ACTIVE_GAME_PKG"
            ;;
          0|OFF)
            prev_pkg="$ACTIVE_GAME_PKG"
            BYPASS_GAME_ACTIVE=0
            BYPASS_AUTO_THERMAL_ON=0
            ACTIVE_GAME_PKG=""
            apply_afme_disarm "SESSION"
            run_game_hook_script "on_stop" "0" "$prev_pkg"
            ;;
        esac
        LAST_ERR="NONE"
        LAST_EVENT="GAME_SESSION_${BYPASS_GAME_ACTIVE}"
        ;;
      ADB_WIFI_ON)
        apply_adb_wifi_on "5555"
        ;;
      ADB_WIFI_ON\ *)
        a_port="$(echo "$cmd_line" | cut -d' ' -f2)"
        apply_adb_wifi_on "$a_port"
        ;;
      ADB_WIFI_OFF)
        apply_adb_wifi_off "ADB_WIFI_OFF"
        ;;
      ADB_WIFI_POLICY\ *)
        a_pol="$(echo "$cmd_line" | cut -d' ' -f2)"
        apply_adb_wifi_policy "$a_pol"
        ;;
      STREAM_LIVE\ *)
        sl_val="$(echo "$cmd_line" | cut -d' ' -f2)"
        case "$sl_val" in
          1|ON|on|true) STREAM_LIVE_ACTIVE=1 ;;
          *) STREAM_LIVE_ACTIVE=0 ;;
        esac
        LAST_ERR="NONE"
        LAST_EVENT="STREAM_LIVE_${STREAM_LIVE_ACTIVE}"
        ;;
      EDGE_GUARD\ *)
        e_mode="$(echo "$cmd_line" | cut -d' ' -f2)"
        apply_edge_guard "$e_mode"
        ;;
      RUN_SCRIPT\ *)
        s_slot="$(echo "$cmd_line" | cut -d' ' -f2)"
        s_state="$(echo "$cmd_line" | cut -d' ' -f3)"
        s_pkg="$(echo "$cmd_line" | cut -d' ' -f4)"
        run_custom_script "$s_slot" "$s_state" "$s_pkg"
        ;;
      SCRIPT_INIT_TEMPLATES)
        init_script_templates
        ;;
      SCRIPT_GAME_HOOKS\ *)
        sh_flag="$(echo "$cmd_line" | cut -d' ' -f2)"
        case "$sh_flag" in
          1|ON|on) SCRIPT_HOOKS_ENABLED=1 ;;
          *) SCRIPT_HOOKS_ENABLED=0 ;;
        esac
        LAST_ERR="NONE"
        LAST_EVENT="SCRIPT_HOOKS_${SCRIPT_HOOKS_ENABLED}"
        log_i "Custom per-game script hooks set to ${SCRIPT_HOOKS_ENABLED}"
        ;;
      PROFILE_ECO)
        apply_game_profile "ECO"
        ;;
      PROFILE_BALANCED)
        apply_game_profile "BALANCED"
        ;;
      PROFILE_SOLARCORE)
        apply_game_profile "SOLARCORE"
        ;;
      PROFILE_LUDICROUS)
        apply_game_profile "LUDICROUS"
        ;;
      REFRESH_RATE\ *)
        target_hz="$(echo "$cmd_line" | cut -d' ' -f2)"
        apply_refresh_rate "$target_hz"
        ;;
      HUNT_MODE\ *)
        target_hunt="$(echo "$cmd_line" | cut -d' ' -f2)"
        target_hint="$(echo "$cmd_line" | cut -d' ' -f3)"
        apply_hunt_mode "$target_hunt" "$target_hint"
        ;;
      HUNT_AUTO_EXIT\ *)
        h_flag="$(echo "$cmd_line" | cut -d' ' -f2)"
        apply_hunt_auto_exit "$h_flag"
        ;;
      COLOR_PRESET\ *)
        c_preset="$(echo "$cmd_line" | cut -d' ' -f2)"
        c_pkg="$(echo "$cmd_line" | cut -d' ' -f3)"
        apply_color_preset "$c_preset" "$c_pkg"
        ;;
      COLOR_MATRIX\ *)
        c_rest="${cmd_line#COLOR_MATRIX }"
        apply_color_matrix $c_rest
        ;;
      GPU_TUNER\ *)
        target_gpu="$(echo "$cmd_line" | cut -d' ' -f2)"
        apply_gpu_tuner "$target_gpu"
        ;;
      GAME_DOWNSCALE\ *)
        ds_pkg="$(echo "$cmd_line" | cut -d' ' -f2)"
        ds_fac="$(echo "$cmd_line" | cut -d' ' -f3)"
        apply_game_downscale "$ds_pkg" "$ds_fac"
        ;;
      DISP_APPLY\ *)
        da_mode="$(echo "$cmd_line" | cut -d' ' -f2)"
        da_scale="$(echo "$cmd_line" | cut -d' ' -f3)"
        da_pkg="$(echo "$cmd_line" | cut -d' ' -f4)"
        apply_disp_mode "$da_mode" "$da_scale" "$da_pkg"
        ;;
      DISP_RESET)
        apply_disp_reset "DISP_RESET"
        ;;
      TOUCH_SET\ *)
        t_mode="$(echo "$cmd_line" | cut -d' ' -f2)"
        t_val="$(echo "$cmd_line" | cut -d' ' -f3)"
        apply_touch_set "$t_mode" "$t_val"
        ;;
      TOUCH_RESET)
        apply_touch_reset
        ;;
      TOUCH_STATE\ *)
        t_state="$(echo "$cmd_line" | cut -d' ' -f2)"
        case "$t_state" in
          1)
            TOUCH_GAME_ACTIVE=1
            LAST_ERR="NONE"
            LAST_EVENT="TOUCH_ACTIVE"
            ;;
          0)
            TOUCH_GAME_ACTIVE=0
            LAST_ERR="NONE"
            LAST_EVENT="TOUCH_IDLE"
            ;;
        esac
        ;;
      NET_LOW_LATENCY\ *)
        n_val="$(echo "$cmd_line" | cut -d' ' -f2)"
        apply_net_low_latency "$n_val"
        ;;
      NET_GAME_PRIO\ *)
        n_val="$(echo "$cmd_line" | cut -d' ' -f2)"
        apply_net_game_prio "$n_val"
        ;;
      NET_BG_LIMIT\ *)
        n_val="$(echo "$cmd_line" | cut -d' ' -f2)"
        n_pkg="$(echo "$cmd_line" | cut -d' ' -f3)"
        apply_net_bg_limit "$n_val" "$n_pkg"
        ;;
      CLEAN_RAM)
        apply_clean_ram ""
        ;;
      CLEAN_RAM\ *)
        target_pkg="$(echo "$cmd_line" | cut -d' ' -f2)"
        apply_clean_ram "$target_pkg"
        ;;
      SYNC_BACKUP)
        sync_backup_to_root
        ;;
      RESTORE_BACKUP)
        restore_backup_to_app
        ;;
      RESET_ALL)
        restore_all "RESET_ALL"
        ;;
      AFME_ARM\ *)
        a_rest="${cmd_line#AFME_ARM }"
        apply_afme_arm $a_rest
        ;;
      AFME_UNARM_PKG\ *)
        u_pkg="$(echo "$cmd_line" | cut -d' ' -f2)"
        apply_afme_unarm_pkg "$u_pkg"
        ;;
      AFME_DISARM)
        apply_afme_disarm "SESSION"
        ;;
      AFME_DISARM\ *)
        d_scope="$(echo "$cmd_line" | cut -d' ' -f2)"
        apply_afme_disarm "$d_scope"
        ;;
      AFME_LIVE\ *)
        l_k="$(echo "$cmd_line" | cut -d' ' -f2)"
        l_v="$(echo "$cmd_line" | cut -d' ' -f3)"
        apply_afme_live "$l_k" "$l_v"
        ;;
      AFME_FILTER_SLOT\ *)
        fs_idx="$(echo "$cmd_line" | cut -d' ' -f2)"
        fs_csv="$(echo "$cmd_line" | cut -d' ' -f3)"
        apply_afme_filter_slot "$fs_idx" "$fs_csv"
        ;;
      AFME_FILTER_APPLY\ *)
        fa_en="$(echo "$cmd_line" | cut -d' ' -f2)"
        fa_n="$(echo "$cmd_line" | cut -d' ' -f3)"
        apply_afme_filter_apply "$fa_en" "$fa_n"
        ;;
      AFME_FILTER_LIVE\ *)
        fl_v="$(echo "$cmd_line" | cut -d' ' -f2)"
        apply_afme_filter_live "$fl_v"
        ;;
      AFME_LUT\ *)
        lut_m="$(echo "$cmd_line" | cut -d' ' -f2)"
        lut_s="$(echo "$cmd_line" | cut -d' ' -f3)"
        apply_afme_lut "$lut_m" "$lut_s"
        ;;
      AFME_DEPTH_FX\ *)
        dfx_m="$(echo "$cmd_line" | cut -d' ' -f2)"
        dfx_s="$(echo "$cmd_line" | cut -d' ' -f3)"
        dfx_p="$(echo "$cmd_line" | cut -d' ' -f4)"
        apply_afme_depth_fx "$dfx_m" "$dfx_s" "$dfx_p"
        ;;
      PING)
        LAST_ERR="NONE"
        LAST_EVENT="PING"
        ;;
      RENICE\ *)
        tpid="$(echo "$cmd_line" | cut -d' ' -f2)"
        case "$tpid" in
          ''|*[!0-9]*) ;;
          *)
            if [ "$tpid" -gt 1000 ] && [ -d "/proc/$tpid" ]; then
              renice -n -5 -p "$tpid" >/dev/null 2>&1 || renice -5 "$tpid" >/dev/null 2>&1
              log_i "Boosted game PID priority: $tpid"
            fi
            ;;
        esac
        ;;
      *)
        log_w "Rejected unknown command: $cmd_line"
        LAST_ERR="INVALID_CMD"
        ;;
    esac
  done < "$proc_file"
  rm -f "$proc_file" 2>/dev/null
  [ "$processed" -eq 1 ] || return 1
  return 0
}

process_command_file() {
  any=0
  if process_one_command_file "$CMD_FILE"; then
    any=1
  fi
  if process_one_command_file "$LAUNCHER_CMD_FILE"; then
    any=1
  fi
  if process_one_command_file "$STREAM_CMD_FILE"; then
    any=1
  fi
  [ "$any" -eq 1 ] || return 1
  publish_state
  return 0
}

# ==================== Inicializacao e Loop Watchdog ====================

trap 'restore_all "DAEMON_STOP"; publish_state; rm -f "$PID_FILE"; exit 0' INT TERM HUP

detect_bypass_node
detect_backlight_node
detect_gpu_node
detect_display_size
detect_afme_engine
capture_factory_defaults
force_charging_enabled

log_i "Started shark_rootd v2.3.0 (pid=$$, bypass=${BYPASS_NODE:-none}/${BYPASS_MODE:-none}, gpu=${GPU_VENDOR}:${GPU_DEVFREQ_DIR:-none}, disp=${PHYS_W}x${PHYS_H}@${PHYS_DPI}dpi, tablet=${PHYS_IS_TABLET}, afme=${AFME_INSTALLED}/vk=${AFME_VK_READY}/gl=${AFME_GL_READY})"

wait_tries=0
while [ ! -d "$APP_DIR" ] && [ "$wait_tries" -lt 60 ]; do
  sleep 2
  wait_tries=$((wait_tries + 1))
done
restore_backup_to_app
publish_state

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
      publish_state
      STATE_REFRESH_TICKS=0
    fi
    sleep 0.5
  else
    SCREEN_OFF_TICKS=0
    DEAD_DOCK_TICKS=0
    STATE_REFRESH_TICKS=$((STATE_REFRESH_TICKS + 1))
    refresh_limit=10
    if pidof "$PERF_PKG" >/dev/null 2>&1 || pidof "$LAUNCHER_PKG" >/dev/null 2>&1 || { [ "$AFME_ARMED" -eq 1 ] && [ "$BYPASS_GAME_ACTIVE" -eq 1 ]; }; then
      refresh_limit=2
    fi
    if [ "$STATE_REFRESH_TICKS" -ge "$refresh_limit" ]; then
      publish_state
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

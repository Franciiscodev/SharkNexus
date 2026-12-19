# [SHARK-PATCH] shark_rootd.d/00_common.sh — Hardware Discovery, Factory Defaults, Power Supply Readers & Shared Helpers
# POSIX sh module (sourced by shark_rootd.sh via '.'; do not execute directly).
# Provides: detect_* (bypass/backlight/gpu/display), sort_freqs_asc, pick_freq_pct,
#           defaults_look_corrupt, capture_factory_defaults, get_default_line,
#           is_charger_online, get_battery_*, is_screen_on, restore_setting_key,
#           resolve_pkg_uid, ensure_ipc_dir.
# ==================== Descoberta Multi-PMIC, Multi-SoC e ROM Flavor ====================

ROM_FLAVOR="MIUI"
detect_rom_flavor() {
  if [ -n "$(getprop ro.miui.ui.version.code 2>/dev/null)" ] || \
     [ -n "$(getprop ro.mi.os.version.code 2>/dev/null)" ]; then
    ROM_FLAVOR="MIUI"
  else
    ROM_FLAVOR="AOSP"
  fi
}

BYPASS_NODE=""
BYPASS_MODE=""
# BYPASS_MODE:
#   enable_node      -> 1=charging, 0=bypass
#   suspend_node     -> 0=charging, 1=bypass (charge_disable / qcom-battery charge_control_en)
#   mca_voter        -> Xiaomi MCA votable (charge_interface): quick off + ichg_limit=1mA (true 0mA bypass)
#   suspend_fallback -> 0=charging, 1=input_suspend

detect_mca_charge_interface() {
  for _mca_dir in /sys/class/xm_power/charger/charge_interface /sys/devices/platform/soc/soc:mca_charge_interface; do
    if [ -w "${_mca_dir}/ichg_limit" ] && [ -w "${_mca_dir}/input_suspend" ] && [ -w "${_mca_dir}/charge_enable" ]; then
      BYPASS_NODE="${_mca_dir}/ichg_limit"
      BYPASS_MODE="mca_voter"
      return 0
    fi
  done
  return 1
}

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
  elif detect_mca_charge_interface; then
    # [SHARK-PATCH] v2.8-nexus: Xiaomi MCA votable bypass (POCO F7 onyx SM8735 / HyperOS 3+ stock kernel)
    :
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
LAST_ERR="NONE"
LAST_EVENT="INIT"
ACTIVE_GAME_PKG=""
APP_UID=""
APP_GID=""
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
is_screen_on() {
  if [ -n "$BACKLIGHT_NODE" ] && [ -r "$BACKLIGHT_NODE" ]; then
    # [SHARK-PATCH] v2.6-nexus: Zero-fork builtin read for backlight state
    b=""
    read -r b < "$BACKLIGHT_NODE" 2>/dev/null
    case "$b" in
      ''|*[!0-9]*) return 0 ;;
      0) return 1 ;;
      *) return 0 ;;
    esac
  fi
  return 0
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

# [SHARK-PATCH] v2.8-nexus: Token-boundary match on ichg_limit voter status (1 mA or 50 mA; rejects 15000)
is_mca_bypass_line() {
  case " ${1} " in
    *"eff_client:shark 1 "*|*"eff_client:shark 50 "*) return 0 ;;
  esac
  return 1
}

is_mca_bypass_active() {
  _mca_f="$1"
  [ -r "$_mca_f" ] || return 1
  while IFS= read -r _ln || [ -n "$_ln" ]; do
    if is_mca_bypass_line "$_ln"; then
      return 0
    fi
  done < "$_mca_f"
  return 1
}

# [SHARK-PATCH] v2.6-nexus: Zero-fork BYPASS_ACTIVE sync from kernel sysfs when shark_telemd owns periodic publish
sync_bypass_active_fast() {
  [ -n "$BYPASS_NODE" ] && [ -r "$BYPASS_NODE" ] || return 0
  if [ "$BYPASS_MODE" = "mca_voter" ]; then
    if is_mca_bypass_active "$BYPASS_NODE"; then
      BYPASS_ACTIVE=1
    else
      BYPASS_ACTIVE=0
    fi
    return 0
  fi
  _bv=""
  read -r _bv < "$BYPASS_NODE" 2>/dev/null || return 0
  if [ "$BYPASS_MODE" = "enable_node" ] && [ "$_bv" = "0" ]; then
    BYPASS_ACTIVE=1
  elif [ "$BYPASS_MODE" = "suspend_node" ] && [ "$_bv" = "1" ]; then
    BYPASS_ACTIVE=1
  elif [ "$BYPASS_MODE" = "suspend_fallback" ] && [ "$_bv" = "1" ]; then
    BYPASS_ACTIVE=1
  else
    BYPASS_ACTIVE=0
  fi
}

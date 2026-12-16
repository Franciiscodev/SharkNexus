# [SHARK-PATCH] shark_rootd.d/10_bypass.sh — Multi-PMIC Bypass Charging Control
# POSIX sh module (sourced by shark_rootd.sh via '.'; do not execute directly).
# Depends on: 00_common.sh (BYPASS_NODE, BYPASS_MODE, is_charger_online, get_battery_capacity), log_i/log_w.
BYPASS_ACTIVE=0
# [SHARK-PATCH] v1.9-overhaul (Fase 8.7): Companion Bypass Floor/Thermal automation + Hunt Intensity
BYPASS_FLOOR_PCT=20
BYPASS_THERMAL_C=0
BYPASS_PAUSED_FOR_FLOOR=0
BYPASS_GAME_ACTIVE=0
BYPASS_AUTO_THERMAL_ON=0
force_charging_enabled() {
  if [ -n "$BYPASS_NODE" ] && [ -w "$BYPASS_NODE" ]; then
    if [ "$BYPASS_MODE" = "enable_node" ]; then
      echo 1 > "$BYPASS_NODE" 2>/dev/null
    elif [ "$BYPASS_MODE" = "suspend_node" ] || [ "$BYPASS_MODE" = "suspend_fallback" ]; then
      echo 0 > "$BYPASS_NODE" 2>/dev/null
    elif [ "$BYPASS_MODE" = "mca_voter" ]; then
      _mca_dir="${BYPASS_NODE%/*}"
      echo "shark buck 15000" > "$BYPASS_NODE" 2>/dev/null
      [ -w "${_mca_dir}/input_suspend" ] && echo "shark quick 0" > "${_mca_dir}/input_suspend" 2>/dev/null
      [ -w "${_mca_dir}/charge_enable" ] && echo "shark quick 1" > "${_mca_dir}/charge_enable" 2>/dev/null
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
  elif [ "$BYPASS_MODE" = "mca_voter" ]; then
    # [SHARK-PATCH] v2.8-nexus: Halt quick Charge Pump and cap buck battery FCC at 1 mA (or 50 mA) while USB powers VSYS
    _mca_dir="${BYPASS_NODE%/*}"
    [ -w "${_mca_dir}/charge_enable" ] && echo "shark quick 0" > "${_mca_dir}/charge_enable" 2>/dev/null
    [ -w "${_mca_dir}/input_suspend" ] && echo "shark quick 1" > "${_mca_dir}/input_suspend" 2>/dev/null
    for _ichg_try in 1 50; do
      echo "shark buck ${_ichg_try}" > "$BYPASS_NODE" 2>/dev/null
      if is_mca_bypass_active "$BYPASS_NODE"; then
        BYPASS_ACTIVE=1
        LAST_ERR="NONE"
        LAST_EVENT="BYPASS_ON"
        log_i "Bypass Charging ENABLED (${BYPASS_NODE}=shark_${_ichg_try}mA, mode=mca_voter, cap=${cap}%)"
        return 0
      fi
    done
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

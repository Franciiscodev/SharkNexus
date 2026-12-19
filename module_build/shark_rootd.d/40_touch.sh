# [SHARK-PATCH] shark_rootd.d/40_touch.sh — Touch HAL, Passive Corner Gesture Monitor & Edge-Gesture Lock
# POSIX sh module (sourced by shark_rootd.sh via '.'; do not execute directly).
# Depends on: TOUCH_HELPER_DEX, 80_telemetry.sh (publish_state at runtime), log_i/log_w.
CORNER_MON_PID=0
CORNER_MON_ACTIVE=0
CORNER_MON_START_TS=0
CORNER_MON_NOTIFIED=0
CORNER_MON_READY_FILE="/data/local/tmp/shark_corner_mon.ready"
CORNER_MON_CFG_FILE="/data/local/tmp/shark_corner_mon.cfg"
BATCH_PRESERVE_CORNER=0
# [SHARK-PATCH] v1.9-overhaul (Fase 8.4): Touch HAL game mode tracking for watchdog failsafe
TOUCH_GAME_ACTIVE=0
EDGE_GUARD_ACTIVE=0
EDGE_GUARD_PREV_GB=""
# [SHARK-PATCH] v2.6-nexus Rev.4: Non-blocking passive corner monitor startup (up to 5s ART cold-start grace)
start_corner_monitor() {
  [ -r "$TOUCH_HELPER_DEX" ] || return 1
  if [ "$CORNER_MON_PID" -gt 0 ] 2>/dev/null && [ -d "/proc/$CORNER_MON_PID" ]; then
    if [ -f "$CORNER_MON_READY_FILE" ]; then
      CORNER_MON_ACTIVE=1
      CORNER_MON_NOTIFIED=1
    fi
    return 0
  fi
  stop_corner_monitor
  rm -f "$CORNER_MON_READY_FILE" 2>/dev/null
  CLASSPATH="$TOUCH_HELPER_DEX" app_process /system/bin com.blackshark.gamedock.SharkCornerGestureMonitor </dev/null >/dev/null 2>&1 3<&- &
  CORNER_MON_PID=$!
  CORNER_MON_ACTIVE=0
  CORNER_MON_NOTIFIED=0
  CORNER_MON_START_TS="$(date +%s 2>/dev/null || echo 0)"
  return 0
}

poll_corner_monitor() {
  [ "$CORNER_MON_PID" -gt 0 ] 2>/dev/null || return 1
  if [ -d "/proc/$CORNER_MON_PID" ] && [ -f "$CORNER_MON_READY_FILE" ]; then
    CORNER_MON_ACTIVE=1
    if [ "$CORNER_MON_NOTIFIED" -eq 0 ]; then
      CORNER_MON_NOTIFIED=1
      log_i "Corner gesture monitor active (pid=${CORNER_MON_PID})"
      publish_state
      cmd activity broadcast --user 0 -a com.blackshark.gamedock.ACTION_CORNER_MONITOR_READY -p "$APP_PKG" </dev/null >/dev/null 2>&1 &
      return 0
    fi
    return 1
  fi
  if ! [ -d "/proc/$CORNER_MON_PID" ]; then
    if [ "$CORNER_MON_NOTIFIED" -eq 0 ]; then
      log_w "Corner gesture monitor exited early — slim bezel fallback enabled"
    fi
    CORNER_MON_PID=0
    CORNER_MON_ACTIVE=0
    CORNER_MON_NOTIFIED=0
    rm -f "$CORNER_MON_READY_FILE" 2>/dev/null
    return 0
  fi
  if [ "$CORNER_MON_NOTIFIED" -eq 0 ]; then
    now_cm="$(date +%s 2>/dev/null || echo 0)"
    if [ "$CORNER_MON_START_TS" -gt 0 ] && [ "$now_cm" -gt 0 ] && [ $((now_cm - CORNER_MON_START_TS)) -ge 5 ]; then
      log_w "Corner gesture monitor timed out (5s) — slim bezel fallback enabled"
      stop_corner_monitor
      return 0
    fi
  fi
  return 1
}

stop_corner_monitor() {
  if [ "$CORNER_MON_PID" -gt 0 ] 2>/dev/null && [ -d "/proc/$CORNER_MON_PID" ]; then
    kill "$CORNER_MON_PID" 2>/dev/null
  fi
  if command -v awk >/dev/null 2>&1; then
    for cmp in $(ps -ef 2>/dev/null | awk '/SharkCornerGestureMonitor/ && !/awk/ {print $2}'); do
      kill "$cmp" 2>/dev/null
    done
  fi
  CORNER_MON_PID=0
  CORNER_MON_ACTIVE=0
  CORNER_MON_START_TS=0
  CORNER_MON_NOTIFIED=0
  rm -f "$CORNER_MON_READY_FILE" 2>/dev/null
}

# [SHARK-PATCH] v2.6-nexus Rev.3: Persist validated corner side/sensitivity for SharkCornerGestureMonitor
apply_corner_cfg() {
  c_side="$1"
  c_sens="$2"
  case "$c_side" in
    both|left|right) ;;
    *) c_side="both" ;;
  esac
  case "$c_sens" in
    0|1|2) ;;
    *) c_sens="1" ;;
  esac
  tmp_cfg="${CORNER_MON_CFG_FILE}.tmp"
  printf 'side=%s\nsens=%s\n' "$c_side" "$c_sens" > "$tmp_cfg" 2>/dev/null
  chmod 0644 "$tmp_cfg" 2>/dev/null
  mv -f "$tmp_cfg" "$CORNER_MON_CFG_FILE" 2>/dev/null
  LAST_ERR="NONE"
  LAST_EVENT="CORNER_CFG"
}
# [SHARK-PATCH] v1.9-overhaul (Fase 8.4): HyperOS Touch HAL root fallback & failsafe (miui.util.ITouchFeature via shark_touch_helper.dex)
apply_touch_set() {
  mode="$1"
  val="$2"
  if [ "$ROM_FLAVOR" = "AOSP" ]; then
    LAST_ERR="NONE"
    return 0
  fi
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
  if [ "$ROM_FLAVOR" = "AOSP" ]; then
    TOUCH_GAME_ACTIVE=0
    LAST_ERR="NONE"
    return 0
  fi
  if [ -r "$TOUCH_HELPER_DEX" ]; then
    CLASSPATH="$TOUCH_HELPER_DEX" app_process /system/bin com.blackshark.gamedock.SharkTouchCli reset 0 >/dev/null 2>&1
  fi
  TOUCH_GAME_ACTIVE=0
  LAST_ERR="NONE"
  LAST_EVENT="TOUCH_RESET"
  log_i "Touch HAL reset to factory defaults"
}
apply_edge_guard() {
  emode="$1"
  if [ "$ROM_FLAVOR" = "AOSP" ]; then
    case "$emode" in
      ON|on|1) EDGE_GUARD_ACTIVE=1; LAST_EVENT="EDGE_GUARD_ON" ;;
      OFF|off|0) EDGE_GUARD_ACTIVE=0; LAST_EVENT="EDGE_GUARD_OFF" ;;
      *) LAST_ERR="INVALID_EDGE_CMD"; return 1 ;;
    esac
    LAST_ERR="NONE"
    log_i "Edge-Gesture Lock (${emode}): gb_boosting skipped on AOSP"
    return 0
  fi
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

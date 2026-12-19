# [SHARK-PATCH] shark_rootd.d/30_display.sh — Refresh Rate Controller & Dynamic Downscaler / iPad View 4:3
# POSIX sh module (sourced by shark_rootd.sh via '.'; do not execute directly).
# Depends on: 00_common.sh (DISP_*, PHYS_*, detect_display_size, get_default_line, restore_setting_key),
#             70_afme.sh (afme_setprop, detect_display_hz at runtime), log_i/log_w.
CURRENT_REFRESH="AUTO"
restore_refresh_rate() {
  def_miui="$(get_default_line "REFRESH_MIUI")"
  def_sec_user="$(get_default_line "REFRESH_SEC_USER")"
  def_user="$(get_default_line "REFRESH_USER")"
  def_peak="$(get_default_line "REFRESH_PEAK")"
  def_min="$(get_default_line "REFRESH_MIN")"
  cmd display clear-user-preferred-display-mode >/dev/null 2>&1
  [ "$ROM_FLAVOR" != "AOSP" ] && restore_setting_key "secure" "miui_refresh_rate" "$def_miui"
  restore_setting_key "secure" "user_refresh_rate" "$def_sec_user"
  restore_setting_key "system" "user_refresh_rate" "$def_user"
  restore_setting_key "system" "peak_refresh_rate" "$def_peak"
  restore_setting_key "system" "min_refresh_rate" "$def_min"
  CURRENT_REFRESH="AUTO"
  if [ "$AFME_INSTALLED" -eq 1 ] && [ "$AFME_ARMED" -eq 1 ]; then
    new_hz="$(detect_display_hz)"
    afme_setprop "persist.sys.afme.display_hz" "$new_hz"
  fi
  LAST_EVENT="REFRESH_AUTO"
  log_i "Refresh Rate restored to stock (miui=${def_miui:-null}, sec_user=${def_sec_user:-null})"
}

find_display_mode_wh_for_hz() {
  # [SHARK-PATCH] v2.6-nexus Rev.4: Handle both single-line and multi-line dumpsys display
  # supportedModes=[...] output and round float fps (e.g. 119.88 -> 120, 144.00002 -> 144).
  fdm_hz="$1"
  dumpsys display </dev/null 2>/dev/null | awk -v hz="$fdm_hz" '
    /supportedModes=\[/ { in_modes=1 }
    in_modes {
      line = $0
      while (match(line, /width=[0-9]+[^}]*fps=[0-9.]+/)) {
        rec = substr(line, RSTART, RLENGTH)
        line = substr(line, RSTART + RLENGTH)
        w=""; h=""; f=0
        if (match(rec, /width=[0-9]+/)) w = substr(rec, RSTART+6, RLENGTH-6)
        if (match(rec, /height=[0-9]+/)) h = substr(rec, RSTART+7, RLENGTH-7)
        if (match(rec, /fps=[0-9.]+/)) f = substr(rec, RSTART+4, RLENGTH-4) + 0
        if (int(f + 0.5) == (hz + 0) && w != "" && h != "") {
          print w " " h
          exit
        }
      }
      if ($0 ~ /\]/) in_modes=0
    }
  ' 2>/dev/null
}

apply_refresh_rate() {
  hz="$1"
  case "$hz" in
    AUTO|0)
      restore_refresh_rate
      ;;
    60|90|120|144)
      # [SHARK-PATCH] v2.6-nexus Rev.4: Match exact supportedModes width/height + live-sync AFME display_hz + isolate stdin
      [ -z "$DISP_W" ] && detect_display_size
      mode_wh="$(find_display_mode_wh_for_hz "$hz")"
      mode_w="${mode_wh%% *}"
      mode_h="${mode_wh##* }"
      case "$mode_w" in ''|*[!0-9]*) mode_w="$DISP_W" ;; esac
      case "$mode_h" in ''|*[!0-9]*) mode_h="$DISP_H" ;; esac
      [ "$ROM_FLAVOR" != "AOSP" ] && settings put secure miui_refresh_rate "$hz" </dev/null >/dev/null 2>&1
      settings put secure user_refresh_rate "$hz" </dev/null >/dev/null 2>&1
      settings put system user_refresh_rate "$hz" </dev/null >/dev/null 2>&1
      settings put system peak_refresh_rate "${hz}.0" </dev/null >/dev/null 2>&1
      settings put system min_refresh_rate "${hz}.0" </dev/null >/dev/null 2>&1
      if [ -n "$mode_w" ] && [ -n "$mode_h" ]; then
        cmd display set-user-preferred-display-mode "$mode_w" "$mode_h" "$hz" </dev/null >/dev/null 2>&1
      fi
      CURRENT_REFRESH="$hz"
      if [ "$AFME_INSTALLED" -eq 1 ] && [ "$AFME_ARMED" -eq 1 ]; then
        afme_setprop "persist.sys.afme.display_hz" "$hz"
      fi
      LAST_ERR="NONE"
      LAST_EVENT="REFRESH_${hz}"
      log_i "Refresh Rate applied: ${hz} Hz (${mode_w}x${mode_h})"
      ;;
    *)
      LAST_ERR="INVALID_HZ"
      log_w "Rejected invalid refresh rate: $hz"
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

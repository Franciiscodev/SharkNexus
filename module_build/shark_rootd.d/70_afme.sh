# [SHARK-PATCH] shark_rootd.d/70_afme.sh — Shark Nexus Graphics Engine (AFME Vulkan + GLES Control)
# POSIX sh module (sourced by shark_rootd.sh via '.'; do not execute directly).
# Depends on: 00_common.sh (resolve_pkg_uid, sort_freqs_asc, pick_freq_pct, get_default_line),
#             20_perf.sh (write_gpu_limits), log_i/log_w.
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
  # [SHARK-PATCH] v3.0-aosp: Require an active/enabled Zygisk runtime (ReZygisk / Zygisk Next / Magisk Zygisk)
  # before reporting OpenGL ES AFME ready, preventing false VK+GL status on AOSP without Zygisk.
  if [ -f /data/local/debug/gles/libAFME_layer.so ]; then
    _zyg_ok=0
    if pidof zygiskd rezygiskd >/dev/null 2>&1; then
      _zyg_ok=1
    else
      for _zm in /data/adb/modules/zygisksu /data/adb/modules/rezygisk /data/adb/modules/zygisk_next /data/adb/modules/neozygisk; do
        if [ -d "$_zm" ] && [ ! -f "$_zm/disable" ] && [ ! -f "$_zm/remove" ]; then
          _zyg_ok=1
          break
        fi
      done
    fi
    if [ "$_zyg_ok" -eq 0 ] && [ -d /data/adb/magisk ]; then
      if command -v magisk >/dev/null 2>&1 && magisk --sqlite "SELECT value FROM settings WHERE key='zygisk'" 2>/dev/null | grep -q 'value=1'; then
        _zyg_ok=1
      fi
    fi
    [ "$_zyg_ok" -eq 1 ] && AFME_GL_READY=1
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
  chmod 0755 /data/misc/framefx 2>/dev/null
  chmod 0700 "$AFME_ARMED_DIR" 2>/dev/null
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

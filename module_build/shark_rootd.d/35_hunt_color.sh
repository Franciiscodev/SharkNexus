# [SHARK-PATCH] shark_rootd.d/35_hunt_color.sh — Hunt Mode (HWC Matrix 1015) & Color Enhancement (HyperOS PQ 31106)
# POSIX sh module (sourced by shark_rootd.sh via '.'; do not execute directly).
# Depends on: log_i/log_w, shared state globals (LAST_ERR, LAST_EVENT).
HUNT_ACTIVE="OFF"
# [SHARK-PATCH] v1.9-overhaul (Fase 8.3): Display Color Enhancement, GPU Control Panel & Game Downscale state
COLOR_MODE="OFF"
COLOR_PKG=""
COLOR_MATRIX=""
HUNT_INTENSITY=100
HUNT_AUTO_EXIT=1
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
      [ "$ROM_FLAVOR" != "AOSP" ] && service call SurfaceFlinger 31106 s16 "" i32 0 i32 0 >/dev/null 2>&1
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
      [ "$ROM_FLAVOR" != "AOSP" ] && service call SurfaceFlinger 31106 s16 "$pkg" i32 1 i32 1 >/dev/null 2>&1
      if [ "$HUNT_ACTIVE" = "OFF" ]; then
        apply_sf_matrix_16 $COLOR_MATRIX
      fi
      LAST_ERR="NONE"
      LAST_EVENT="COLOR_BRIGHT_COLORED"
      log_i "Color Enhancement applied: BRIGHT_COLORED (pkg=${pkg:-none}, rom=${ROM_FLAVOR})"
      ;;
    BRIGHT|2)
      COLOR_MODE="BRIGHT"
      COLOR_PKG="$pkg"
      COLOR_MATRIX="1.1602 -0.0270 -0.0270 0 -0.0910 1.0962 -0.0910 0 -0.0092 -0.0092 1.1780 0 0.080 0.080 0.080 1"
      [ "$ROM_FLAVOR" != "AOSP" ] && service call SurfaceFlinger 31106 s16 "$pkg" i32 2 i32 1 >/dev/null 2>&1
      if [ "$HUNT_ACTIVE" = "OFF" ]; then
        apply_sf_matrix_16 $COLOR_MATRIX
      fi
      LAST_ERR="NONE"
      LAST_EVENT="COLOR_BRIGHT"
      log_i "Color Enhancement applied: BRIGHT (pkg=${pkg:-none}, rom=${ROM_FLAVOR})"
      ;;
    VIVID|3)
      COLOR_MODE="VIVID"
      COLOR_PKG="$pkg"
      COLOR_MATRIX="1.5170 -0.1018 -0.1018 0 -0.3424 1.2764 -0.3424 0 -0.0346 -0.0346 1.5842 0 -0.040 -0.040 -0.040 1"
      [ "$ROM_FLAVOR" != "AOSP" ] && service call SurfaceFlinger 31106 s16 "$pkg" i32 3 i32 1 >/dev/null 2>&1
      if [ "$HUNT_ACTIVE" = "OFF" ]; then
        apply_sf_matrix_16 $COLOR_MATRIX
      fi
      LAST_ERR="NONE"
      LAST_EVENT="COLOR_VIVID"
      log_i "Color Enhancement applied: VIVID (pkg=${pkg:-none}, rom=${ROM_FLAVOR})"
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
  [ "$ROM_FLAVOR" != "AOSP" ] && service call SurfaceFlinger 31106 s16 "" i32 0 i32 0 >/dev/null 2>&1
  if [ "$HUNT_ACTIVE" = "OFF" ]; then
    apply_sf_matrix_16 "$@"
  fi
  LAST_ERR="NONE"
  LAST_EVENT="COLOR_CUSTOM"
  log_i "Color Enhancement applied: CUSTOM matrix"
}

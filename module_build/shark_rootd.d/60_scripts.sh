# [SHARK-PATCH] shark_rootd.d/60_scripts.sh — Custom Root Scripts (#13) & Game Hooks
# POSIX sh module (sourced by shark_rootd.sh via '.'; do not execute directly).
# Depends on: SHARK_SCRIPTS_DIR, SCRIPT_RESULT_FILE, log_i/log_w.
SCRIPT_HOOKS_ENABLED=0
SCRIPT_SLOT_1=0
SCRIPT_SLOT_2=0
SCRIPT_SLOT_3=0
SCRIPT_SLOT_4=0
SCRIPT_LAST_SLOT=0
SCRIPT_LAST_RC=0
SCRIPT_LAST_OUT=""
SCRIPT_LAST_TS=0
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

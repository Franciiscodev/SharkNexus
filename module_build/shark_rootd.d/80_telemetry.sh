# [SHARK-PATCH] shark_rootd.d/80_telemetry.sh — Native C++ Telemetry Bridge (shark_telemd v2.5.0) + POSIX Fallback
# POSIX sh module (sourced by shark_rootd.sh via '.'; do not execute directly).
#
# Primary path (0 forks/tick in steady state):
#   - Delegates periodic + event-driven telemetry (sysfs, /proc/stat, wlan0 IP, /dev/socket/logdr AFME-STATS,
#     atomic 4-app SELinux state publish) to native C++20 sidecar daemon bin/shark_telemd via /dev/.shark_ipc/ctrl_state + SIGUSR1.
# Automatic fallback path:
#   - If bin/shark_telemd is missing or unavailable, publish_state() transparently runs publish_state_sh().

TELEMD_BIN="${SCRIPT_DIR}/bin/shark_telemd"
[ -x "$TELEMD_BIN" ] || TELEMD_BIN="/data/adb/modules/sharkspace_hyperos_port/bin/shark_telemd"
TELEMD_IPC_DIR="/dev/.shark_ipc"
TELEMD_CTRL_FILE="${TELEMD_IPC_DIR}/ctrl_state"
TELEMD_CTRL_TMP="${TELEMD_IPC_DIR}/ctrl_state.tmp"
TELEMD_PID_FILE="${TELEMD_IPC_DIR}/telemd.pid"
TELEMD_PID=0
TELEMD_RESPAWN_COOLDOWN=0

# [SHARK-PATCH] v2.6-nexus: Zero-fork zombie-aware liveness check + automatic reap via /proc/<pid>/stat
is_telemd_alive() {
  [ "$TELEMD_PID" -gt 1 ] 2>/dev/null || return 1
  [ -r "/proc/$TELEMD_PID/stat" ] || { TELEMD_PID=0; return 1; }
  _ts=""
  read -r _ts < "/proc/$TELEMD_PID/stat" 2>/dev/null || { TELEMD_PID=0; return 1; }
  case "${_ts#*) }" in
    Z*|X*|x*)
      wait "$TELEMD_PID" 2>/dev/null
      TELEMD_PID=0
      return 1
      ;;
  esac
  return 0
}

write_telemd_ctrl_state() {
  if [ ! -d "$TELEMD_IPC_DIR" ]; then
    mkdir -p "$TELEMD_IPC_DIR" 2>/dev/null || return 1
    chmod 0700 "$TELEMD_IPC_DIR" 2>/dev/null
  fi
  _gfa=0
  if [ "$BYPASS_ACTIVE" -eq 1 ] || [ "$BYPASS_PAUSED_FOR_FLOOR" -eq 1 ] || [ "$CURRENT_PROFILE" != "BALANCED" ] || [ "$CURRENT_REFRESH" != "AUTO" ] || [ "$HUNT_ACTIVE" != "OFF" ] || [ "$COLOR_MODE" != "OFF" ] || [ "$GPU_TUNER_MODE" != "STANDARD" ] || [ "$TOUCH_GAME_ACTIVE" -eq 1 ] || [ "$EDGE_GUARD_ACTIVE" -eq 1 ] || [ "$DISP_WM_OVERRIDDEN" -eq 1 ] || [ "$NET_LOW_LATENCY_ACTIVE" -eq 1 ] || [ "$NET_GAME_PRIO_ACTIVE" -eq 1 ] || [ "$NET_BG_LIMIT_ACTIVE" -eq 1 ] || [ "$AFME_GPU_FLOOR_ACTIVE" -eq 1 ] || { [ "$BYPASS_GAME_ACTIVE" -eq 1 ] && [ "$BYPASS_THERMAL_C" -gt 0 ]; }; then
    _gfa=1
  fi
  printf '%s\n' \
    "daemon_ver=2.6.0" \
    "module_ver=${MODULE_VER:-v3.0-nexus}" \
    "module_ver_code=${MODULE_VER_CODE:-33}" \
    "daemon_pid=$$" \
    "monitor_overlay_active=${MONITOR_OVERLAY_ACTIVE:-0}" \
    "bypass_node=${BYPASS_NODE}" \
    "bypass_mode=${BYPASS_MODE:-none}" \
    "gpu_devfreq_dir=${GPU_DEVFREQ_DIR}" \
    "gpu_vendor=${GPU_VENDOR:-none}" \
    "backlight_node=${BACKLIGHT_NODE}" \
    "shark_scripts_dir=${SHARK_SCRIPTS_DIR}" \
    "corner_mon_ready_file=${CORNER_MON_READY_FILE}" \
    "corner_mon_pid=${CORNER_MON_PID:-0}" \
    "stream_live=${STREAM_LIVE_ACTIVE:-0}" \
    "last_clean_ram_mb=${LAST_CLEAN_RAM_MB:-0}" \
    "last_clean_ram_procs=${LAST_CLEAN_RAM_PROCS:-0}" \
    "last_clean_ram_ts=${LAST_CLEAN_RAM_TS:-0}" \
    "bypass_paused=${BYPASS_PAUSED_FOR_FLOOR:-0}" \
    "bypass_floor=${BYPASS_FLOOR_PCT:-20}" \
    "bypass_thermal=${BYPASS_THERMAL_C:-0}" \
    "bypass_game_active=${BYPASS_GAME_ACTIVE:-0}" \
    "game_features_active=${_gfa}" \
    "profile=${CURRENT_PROFILE:-BALANCED}" \
    "refresh_rate=${CURRENT_REFRESH:-AUTO}" \
    "disp_phys_w=${PHYS_W:-0}" \
    "disp_phys_h=${PHYS_H:-0}" \
    "disp_phys_dpi=${PHYS_DPI:-0}" \
    "disp_is_tablet=${PHYS_IS_TABLET:-0}" \
    "disp_mode=${DISP_MODE:-NATIVE}" \
    "disp_scale=${DISP_SCALE:-1.0}" \
    "disp_cur_w=${DISP_CUR_W:-0}" \
    "disp_cur_h=${DISP_CUR_H:-0}" \
    "disp_cur_dpi=${DISP_CUR_DPI:-0}" \
    "disp_wm_overridden=${DISP_WM_OVERRIDDEN:-0}" \
    "hunt_mode=${HUNT_ACTIVE:-OFF}" \
    "hunt_intensity=${HUNT_INTENSITY:-100}" \
    "hunt_auto_exit=${HUNT_AUTO_EXIT:-1}" \
    "color_mode=${COLOR_MODE:-OFF}" \
    "gpu_tuner=${GPU_TUNER_MODE:-STANDARD}" \
    "touch_game_mode=${TOUCH_GAME_ACTIVE:-0}" \
    "edge_guard_active=${EDGE_GUARD_ACTIVE:-0}" \
    "net_low_latency=${NET_LOW_LATENCY_ACTIVE:-0}" \
    "net_game_prio=${NET_GAME_PRIO_ACTIVE:-0}" \
    "net_bg_limit=${NET_BG_LIMIT_ACTIVE:-0}" \
    "adb_wifi_active=${ADB_WIFI_ACTIVE:-0}" \
    "adb_wifi_port=${ADB_WIFI_PORT:-5555}" \
    "adb_wifi_ip=${ADB_WIFI_IP}" \
    "adb_wifi_policy=${ADB_WIFI_POLICY:-SCREEN_OFF}" \
    "script_slot_states=${SCRIPT_SLOT_1},${SCRIPT_SLOT_2},${SCRIPT_SLOT_3},${SCRIPT_SLOT_4}" \
    "script_hooks_enabled=${SCRIPT_HOOKS_ENABLED:-0}" \
    "script_last_slot=${SCRIPT_LAST_SLOT:-0}" \
    "script_last_rc=${SCRIPT_LAST_RC:-0}" \
    "script_last_out=${SCRIPT_LAST_OUT}" \
    "script_last_ts=${SCRIPT_LAST_TS:-0}" \
    "afme_installed=${AFME_INSTALLED:-0}" \
    "afme_vk_ready=${AFME_VK_READY:-0}" \
    "afme_gl_ready=${AFME_GL_READY:-0}" \
    "afme_armed=${AFME_ARMED:-0}" \
    "afme_pkg=${AFME_ACTIVE_PKG}" \
    "afme_fg=${AFME_FG:-0}" \
    "afme_mult=${AFME_MULT:-2}" \
    "afme_method=${AFME_METHOD:-0}" \
    "afme_interp=${AFME_INTERP:-0}" \
    "afme_sgsr=${AFME_SGSR:-0}" \
    "afme_af=${AFME_AF:-0}" \
    "afme_lod=${AFME_LOD:-0.0}" \
    "afme_game_vrs=${AFME_GAME_VRS:-0}" \
    "afme_gpu_floor=${AFME_GPU_FLOOR_ACTIVE:-0}" \
    "afme_filter_on=${AFME_FILTER_ON:-0}" \
    "afme_filter_n=${AFME_FILTER_N:-0}" \
    "afme_lut=${AFME_LUT:-0}" \
    "afme_lut_strength=${AFME_LUT_STRENGTH:-0.85}" \
    "afme_hud_clean=${AFME_HUD_CLEAN:-0}" \
    "afme_depth_fx=${AFME_DEPTH_FX:-0}" \
    "afme_depth_strength=${AFME_DEPTH_STRENGTH:-0.70}" \
    "afme_depth_param=${AFME_DEPTH_PARAM:-0.50}" \
    "last_err=${LAST_ERR:-NONE}" \
    "last_event=${LAST_EVENT:-INIT}" \
    > "$TELEMD_CTRL_TMP" 2>/dev/null || return 1
  mv -f "$TELEMD_CTRL_TMP" "$TELEMD_CTRL_FILE" 2>/dev/null || return 1
  return 0
}

start_telemd() {
  if [ ! -x "$TELEMD_BIN" ]; then
    chmod 0755 "$TELEMD_BIN" 2>/dev/null
  fi
  [ -x "$TELEMD_BIN" ] || return 1
  if [ -f "$TELEMD_PID_FILE" ]; then
    _old_tpid=""
    read -r _old_tpid < "$TELEMD_PID_FILE" 2>/dev/null
    case "$_old_tpid" in
      ''|*[!0-9]*) ;;
      *)
        if [ "$_old_tpid" -gt 1 ] && [ "$_old_tpid" != "$$" ] && [ -d "/proc/$_old_tpid" ]; then
          kill -TERM "$_old_tpid" 2>/dev/null
        fi
        ;;
    esac
  fi
  write_telemd_ctrl_state || return 1
  "$TELEMD_BIN" --ctrl "$TELEMD_CTRL_FILE" --pidfile "$TELEMD_PID_FILE" --parent-pid "$$" </dev/null >/dev/null 2>&1 &
  TELEMD_PID=$!
  log_i "Started shark_telemd v2.6.0 (pid=${TELEMD_PID}, bin=${TELEMD_BIN})"
  return 0
}

stop_telemd() {
  write_telemd_ctrl_state 2>/dev/null || true
  if is_telemd_alive; then
    kill -TERM "$TELEMD_PID" 2>/dev/null
    _wait_i=0
    while [ "$_wait_i" -lt 4 ] && [ -d "/proc/$TELEMD_PID" ]; do
      sleep 0.1
      _wait_i=$((_wait_i + 1))
    done
    if [ -d "/proc/$TELEMD_PID" ]; then
      kill -KILL "$TELEMD_PID" 2>/dev/null
    fi
    wait "$TELEMD_PID" 2>/dev/null
  fi
  TELEMD_PID=0
  rm -f "$TELEMD_PID_FILE" "$TELEMD_CTRL_TMP" "$TELEMD_CTRL_FILE" 2>/dev/null
}

maybe_respawn_telemd() {
  [ -x "$TELEMD_BIN" ] || return 1
  if [ "$TELEMD_RESPAWN_COOLDOWN" -gt 0 ]; then
    TELEMD_RESPAWN_COOLDOWN=$((TELEMD_RESPAWN_COOLDOWN - 1))
    return 1
  fi
  TELEMD_RESPAWN_COOLDOWN=30
  start_telemd
}

# --- POSIX Shell Fallback Readers (used automatically if shark_telemd is unavailable) ---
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
publish_state_sh() {
  ensure_ipc_dir || return
  supported=0
  [ -n "$BYPASS_NODE" ] && supported=1
  charger=0
  is_charger_online && charger=1
  cap="$(get_battery_capacity)"
  cur_ma="$(get_battery_current_ma)"
  temp_c="$(get_battery_temp_c)"
  bnode_val="-1"
  if [ "$BYPASS_MODE" = "mca_voter" ] && [ -n "$BYPASS_NODE" ]; then
    bnode_val="$(tr '\r\n' ' ' < "$BYPASS_NODE" 2>/dev/null | sed 's/ *$//')"
    [ -n "$bnode_val" ] || bnode_val="-1"
    if is_mca_bypass_active "$BYPASS_NODE"; then
      BYPASS_ACTIVE=1
    else
      BYPASS_ACTIVE=0
    fi
  else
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
  bat_power_mw=0
  _abs_ma="$cur_ma"
  case "$_abs_ma" in -*) _abs_ma="${_abs_ma#-}" ;; esac
  if [ "${bat_volt_mv:-0}" -gt 0 ] 2>/dev/null && [ "${_abs_ma:-0}" -gt 0 ] 2>/dev/null; then
    bat_power_mw="$(( (bat_volt_mv * _abs_ma) / 1000 ))"
  fi
  cpu_temp_c="0.0"; gpu_temp_c="0.0"; skin_temp_c="0.0"
  if command -v awk >/dev/null 2>&1; then
    _tz_res="$(awk '
      function fmt(raw) {
        if (raw <= 0 || raw > 150000) return 0
        if (raw >= 1000) return int(raw / 100)
        if (raw >= 150) return int(raw)
        return int(raw * 10)
      }
      BEGIN { ct=0; gt=0; st=0; }
      FNR == 1 {
        t = tolower($0);
        sub(/\r$/, "", t);
        fn = FILENAME;
        sub(/\/type$/, "/temp", fn);
        if ((getline v < fn) <= 0) { close(fn); next }
        close(fn);
        d = fmt(v + 0);
        if (d <= 0 || d > 1300) next;
        if (index(t, "cpuss") || index(t, "cpu-") || index(t, "cpu_") || index(t, "mtktscpu") || index(t, "big") || index(t, "prime")) {
          if (d > ct) ct = d;
        }
        if (index(t, "gpuss") || index(t, "gpu-") || index(t, "gpu_") || index(t, "mtktsgpu") || t == "gpu") {
          if (d > gt) gt = d;
        }
        if (index(t, "skin") || index(t, "xo-therm") || index(t, "xo_therm") || index(t, "quiet") || index(t, "board_therm") || index(t, "shell_") || index(t, "mtktsap")) {
          if (d > st) st = d;
        }
      }
      END {
        printf "%.1f %.1f %.1f\n", ct/10.0, gt/10.0, st/10.0
      }' /sys/class/thermal/thermal_zone*/type 2>/dev/null)"
    if [ -n "$_tz_res" ]; then
      read -r cpu_temp_c gpu_temp_c skin_temp_c <<EOF
$_tz_res
EOF
    fi
  fi
  ram_used_mb=0; ram_total_mb=0; ram_used_pct=-1
  if [ -r /proc/meminfo ] && command -v awk >/dev/null 2>&1; then
    _ram_res="$(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} /^MemFree:/{f=$2} END{
      if (t>0) {
        if (a<=0) a=f; if (a>t) a=t; u=t-a;
        printf "%d %d %d\n", int(u/1024), int(t/1024), int((u*100)/t)
      } else print "0 0 -1"
    }' /proc/meminfo 2>/dev/null)"
    if [ -n "$_ram_res" ]; then
      read -r ram_used_mb ram_total_mb ram_used_pct <<EOF
$_ram_res
EOF
    fi
  fi
  live_fps="$(read_live_fps)"
  live_gpu_busy="$(read_live_gpu_busy)"
  update_live_cpu_load
  if is_screen_on; then
    ADB_WIFI_IP="$(detect_wlan_ip)"
  fi
  script_slots_present="$(scan_script_slots)"
  read_afme_stats
  now_s="$(date +%s 2>/dev/null)"

  # [SHARK-PATCH] v2.6-nexus: Passive zero-blocking corner gesture monitor status
  if [ "$CORNER_MON_PID" -gt 0 ] 2>/dev/null && [ -d "/proc/$CORNER_MON_PID" ] && [ -f "$CORNER_MON_READY_FILE" ]; then
    CORNER_MON_ACTIVE=1
  else
    CORNER_MON_ACTIVE=0
  fi

  cat > "$STATE_TMP" <<EOF
daemon_ver=2.6.0
module_ver=${MODULE_VER:-v3.0-nexus}
module_ver_code=${MODULE_VER_CODE:-33}
stream_live=${STREAM_LIVE_ACTIVE:-0}
corner_monitor=${CORNER_MON_ACTIVE:-0}
last_clean_ram_mb=${LAST_CLEAN_RAM_MB:-0}
last_clean_ram_procs=${LAST_CLEAN_RAM_PROCS:-0}
last_clean_ram_ts=${LAST_CLEAN_RAM_TS:-0}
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
battery_power_mw=${bat_power_mw:-0}
battery_status=${bat_status:-Unknown}
cpu_temp_c=${cpu_temp_c:-0.0}
gpu_temp_c=${gpu_temp_c:-0.0}
skin_temp_c=${skin_temp_c:-0.0}
ram_used_mb=${ram_used_mb:-0}
ram_total_mb=${ram_total_mb:-0}
ram_used_pct=${ram_used_pct:--1}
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
telemetry_engine=sh
telemetry_pid=0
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

# [SHARK-PATCH] v2.6-nexus: Unified publish_state entrypoint (C++ shark_telemd fast-path + automatic POSIX fallback)
publish_state() {
  if is_telemd_alive; then
    sync_bypass_active_fast
    if write_telemd_ctrl_state; then
      kill -USR1 "$TELEMD_PID" 2>/dev/null && return 0
    fi
  fi
  publish_state_sh
}

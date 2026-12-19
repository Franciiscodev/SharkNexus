# [SHARK-PATCH] shark_rootd.d/90_ipc_backup.sh — IPC Command Dispatcher, Backup Mirror & Full Hardware Reset
# POSIX sh module (sourced by shark_rootd.sh via '.'; do not execute directly).
# Depends on: all feature modules (10_bypass..80_telemetry), 00_common.sh (ensure_ipc_dir), log_i/log_w.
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
    if [ "$reason" != "RESET_ALL" ] || [ "${BATCH_PRESERVE_CORNER:-0}" -ne 1 ]; then
      apply_edge_guard "OFF"
    fi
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
  # [SHARK-PATCH] v2.6-nexus Rev.4: Keep prearmed game markers across HyperOS GameDock reclaim
  # (AUTO_OFF_DOCK_DEAD) and skip mid-launch RESET_ALL AFME teardown when GAME_SESSION 1 is queued.
  if [ "$reason" = "DAEMON_STOP" ]; then
    apply_afme_disarm "ALL"
  elif [ "$reason" = "RESET_ALL" ] && [ "${BATCH_PRESERVE_CORNER:-0}" -eq 1 ]; then
    log_i "Preserving AFME session state across queued RESET_ALL (pending GAME_SESSION 1)"
  elif [ "$AFME_ARMED" -eq 1 ] || [ "$AFME_GPU_FLOOR_ACTIVE" -eq 1 ]; then
    apply_afme_disarm "SESSION"
  fi
  # [SHARK-PATCH] v2.0-phase9a: Wireless ADB persists across game switches; close only on DAEMON_STOP or policy triggers
  if [ "$ADB_WIFI_ACTIVE" -eq 1 ] && [ "$reason" = "DAEMON_STOP" ]; then
    apply_adb_wifi_off "ADB_WIFI_DAEMON_STOP"
  fi
  # [SHARK-PATCH] v2.6-nexus Rev.3: Preserve passive corner monitor across mid-launch RESET_ALL when GAME_SESSION 1 is queued in the same batch
  if [ "$reason" != "RESET_ALL" ] || [ "${BATCH_PRESERVE_CORNER:-0}" -ne 1 ]; then
    stop_corner_monitor
  else
    log_i "Preserving corner gesture monitor across queued RESET_ALL (pending GAME_SESSION 1)"
  fi
  if [ "$reason" = "DAEMON_STOP" ] || [ "$reason" = "RESET_ALL" ]; then
    if [ "${BATCH_PRESERVE_CORNER:-0}" -ne 1 ] || [ "$reason" = "DAEMON_STOP" ]; then
      MONITOR_OVERLAY_ACTIVE=0
    fi
  fi
  LAST_EVENT="${reason:-RESET_ALL}"
  log_i "Full hardware reset completed (reason=${LAST_EVENT})"
}
# ==================== IPC Seguro e Backup Mirror ====================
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
process_one_command_file() {
  src_file="$1"
  [ -f "$src_file" ] || return 1
  proc_file="${src_file}.proc"
  mv -f "$src_file" "$proc_file" 2>/dev/null || return 1
  # [SHARK-PATCH] v2.6-nexus Rev.3: Pre-scan batch so mid-launch RESET_ALL before GAME_SESSION 1 never kills SharkCornerGestureMonitor
  batch_last_gs_on=0
  scan_ln=0
  while IFS= read -r scan_raw || [ -n "$scan_raw" ]; do
    scan_ln=$((scan_ln + 1))
    case "$scan_raw" in
      GAME_SESSION\ 1*|GAME_SESSION\ ON*) batch_last_gs_on="$scan_ln" ;;
      GAME_SESSION\ 0*|GAME_SESSION\ OFF*) batch_last_gs_on=0 ;;
    esac
  done < "$proc_file"
  # [SHARK-PATCH] v3.0-aosp: Pre-warm passive corner monitor immediately when GAME_SESSION 1 is queued
  # so ART cold-start overlaps with game profile/network/display setup instead of lagging 3-5s behind.
  if [ "$batch_last_gs_on" -gt 0 ]; then
    start_corner_monitor
  fi
  cur_ln=0
  processed=0
  # [SHARK-PATCH] v2.6-nexus Rev.4: Read command queue from dedicated FD 3 so child Android CLI tools
  # (am/cmd/dumpsys/settings/app_process) can never inherit or drain stdin (fd 0) from $proc_file.
  while IFS= read -r raw_line <&3 || [ -n "$raw_line" ]; do
    cur_ln=$((cur_ln + 1))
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
            start_corner_monitor
            run_game_hook_script "on_start" "1" "$ACTIVE_GAME_PKG"
            ;;
          0|OFF)
            prev_pkg="$ACTIVE_GAME_PKG"
            BYPASS_GAME_ACTIVE=0
            BYPASS_AUTO_THERMAL_ON=0
            ACTIVE_GAME_PKG=""
            stop_corner_monitor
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
      MONITOR_ACTIVE\ *)
        mo_val="$(echo "$cmd_line" | cut -d' ' -f2)"
        case "$mo_val" in
          1|ON|on|true) MONITOR_OVERLAY_ACTIVE=1 ;;
          *) MONITOR_OVERLAY_ACTIVE=0 ;;
        esac
        LAST_ERR="NONE"
        LAST_EVENT="MONITOR_ACTIVE_${MONITOR_OVERLAY_ACTIVE}"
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
      CORNER_CFG\ *)
        cc_side="$(echo "$cmd_line" | cut -d' ' -f2)"
        cc_sens="$(echo "$cmd_line" | cut -d' ' -f3)"
        apply_corner_cfg "$cc_side" "$cc_sens"
        ;;
      RESET_ALL)
        if [ "$batch_last_gs_on" -gt "$cur_ln" ] 2>/dev/null; then
          BATCH_PRESERVE_CORNER=1
        else
          BATCH_PRESERVE_CORNER=0
        fi
        restore_all "RESET_ALL"
        BATCH_PRESERVE_CORNER=0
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
  done 3< "$proc_file"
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

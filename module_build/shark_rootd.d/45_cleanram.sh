# [SHARK-PATCH] shark_rootd.d/45_cleanram.sh — HyperOS 4 Async CleanRAM Engine
# POSIX sh module (sourced by shark_rootd.sh via '.'; do not execute directly).
# Depends on: log_i, shared state globals (LAST_EVENT).
LAST_CLEAN_RAM_MB=0
LAST_CLEAN_RAM_PROCS=0
LAST_CLEAN_RAM_TS=0
CLEAN_RAM_RESULT_FILE="/dev/shark_clean_ram_result"
CLEAN_RAM_WORKER_PID=0
# [SHARK-PATCH] v2.6-nexus: Multi-stage real HyperOS CleanRAM engine (safe oom_score_adj >= 500 user proc reclaim + kernel page cache drop + meminfo delta telemetry)
read_meminfo_kb() {
  awk '/^MemAvailable:/{avail=$2} /^MemFree:/{free=$2} END{print avail+0, free+0}' /proc/meminfo 2>/dev/null
}

# [SHARK-PATCH] v2.6-nexus Rev.4: Non-blocking async CleanRAM engine (zero main-loop stall,
# gentle am kill for oom_score_adj 500..899, SIGKILL strictly for cached >= 900).
apply_clean_ram() {
  game_pkg="$1"
  # Strict package-name allowlist validation
  case "$game_pkg" in
    *[!a-zA-Z0-9._]*) game_pkg="" ;;
  esac

  # Prevent overlapping CleanRAM workers
  if [ "$CLEAN_RAM_WORKER_PID" -gt 0 ] 2>/dev/null && [ -d "/proc/$CLEAN_RAM_WORKER_PID" ]; then
    return 0
  fi

  (
    ime_pkg="$(settings get secure default_input_method </dev/null 2>/dev/null | cut -d/ -f1 | tr -d '\r\n')"
    # [SHARK-PATCH] AOSP Port: Dynamically protect the active HOME launcher (e.g. Quickstep/Launcher3/Pixel/Lawnchair)
    home_pkg="$(cmd package resolve-activity --brief -c android.intent.category.HOME -a android.intent.action.MAIN </dev/null 2>/dev/null | tail -n 1 | cut -d/ -f1 | tr -d '\r\n')"
    wl="com.blackshark.gamedock,com.blackshark.gamelauncher,com.blackshark.performancemaster,com.blackshark.barrage,com.blackshark.discovery,com.blackshark.gamesupport,com.blackshark.bsperipheral,com.blackshark.sharkman,com.blackshark.stream,com.android.systemui,com.android.launcher3,com.google.android.apps.nexuslauncher,com.miui.home,com.mi.android.globallauncher,com.miui.securitycenter,com.miui.securityadd,com.miui.screenrecorder,com.miui.vpnsdkmanager,com.xiaomi.gamecenter,com.xiaomi.migameservice,com.xiaomi.macro,com.xiaomi.barrage,com.mi.health,com.xiaomi.wearable,com.tencent.soter.soterserver,org.ifaa.aidl.manager,com.miui.msa.global,com.google.android.gms,com.google.android.gsf,com.android.vending"
    [ -n "$game_pkg" ] && wl="${game_pkg},${wl}"
    [ -n "$ime_pkg" ] && wl="${ime_pkg},${wl}"
    [ -n "$home_pkg" ] && wl="${home_pkg},${wl}"

    before_mem="$(read_meminfo_kb)"
    before_avail="${before_mem%% *}"
    before_free="${before_mem##* }"
    case "$before_avail" in ''|*[!0-9]*) before_avail=0 ;; esac
    case "$before_free" in ''|*[!0-9]*) before_free=0 ;; esac

    if [ "$ROM_FLAVOR" != "AOSP" ]; then
      am broadcast -a com.android.systemui.taskmanager.Clear \
        --ei clean_type 0 \
        --esal protected_pkgnames "$wl" </dev/null >/dev/null 2>&1 &
    fi
    am kill-all </dev/null >/dev/null 2>&1

    killed_procs=0
    killed_pkgs_seen=","
    for pdir in /proc/[0-9]*; do
      read -r adj < "${pdir}/oom_score_adj" 2>/dev/null || continue
      case "$adj" in
        ''|*[!0-9-]*) continue ;;
      esac
      [ "$adj" -ge 500 ] 2>/dev/null || continue

      pid="${pdir##*/}"
      [ "$pid" -gt 100 ] 2>/dev/null || continue

      uid=""
      while IFS=" 	" read -r st_key st_val _; do
        if [ "$st_key" = "Uid:" ]; then
          uid="$st_val"
          break
        fi
      done < "${pdir}/status" 2>/dev/null
      case "$uid" in
        ''|*[!0-9]*) continue ;;
      esac
      [ "$uid" -ge 10000 ] 2>/dev/null || continue

      cmd="$(tr '\0' ' ' < "${pdir}/cmdline" 2>/dev/null)"
      cmd="${cmd%% *}"
      [ -n "$cmd" ] || continue
      pkg="${cmd%%:*}"
      case "$pkg" in
        *.* ) ;;
        * ) continue ;;
      esac
      case "$pkg" in
        com.blackshark.*|android|com.android.systemui|com.miui.home|com.miui.securitycenter) continue ;;
      esac
      case ",${wl}," in
        *",${pkg},"*) continue ;;
      esac

      case "$killed_pkgs_seen" in
        *",${pkg},"*) ;;
        *)
          killed_pkgs_seen="${killed_pkgs_seen}${pkg},"
          am kill --user 0 "$pkg" </dev/null >/dev/null 2>&1
          killed_procs=$((killed_procs + 1))
          ;;
      esac
      # Only SIGKILL truly cached background apps (CACHED_APP_MIN_ADJ = 900);
      # leave 500..899 (PREVIOUS / SERVICE_B / companion overlays) to graceful am kill.
      if [ -d "$pdir" ] && [ "$adj" -ge 900 ] 2>/dev/null; then
        kill -9 "$pid" >/dev/null 2>&1
      fi
    done

    echo 3 > /proc/sys/vm/drop_caches 2>/dev/null
    sleep 0.1

    after_mem="$(read_meminfo_kb)"
    after_avail="${after_mem%% *}"
    after_free="${after_mem##* }"
    case "$after_avail" in ''|*[!0-9]*) after_avail="$before_avail" ;; esac
    case "$after_free" in ''|*[!0-9]*) after_free="$before_free" ;; esac

    delta_avail_mb=$(( (after_avail - before_avail) / 1024 ))
    delta_free_mb=$(( (after_free - before_free) / 1024 ))
    freed_mb="$delta_avail_mb"
    [ "$delta_free_mb" -gt "$freed_mb" ] 2>/dev/null && freed_mb="$delta_free_mb"
    [ "$freed_mb" -lt 0 ] 2>/dev/null && freed_mb=0

    printf '%s|%s|%s\n' "$freed_mb" "$killed_procs" "${game_pkg:-none}" > "${CLEAN_RAM_RESULT_FILE}.tmp" 2>/dev/null
    mv -f "${CLEAN_RAM_RESULT_FILE}.tmp" "$CLEAN_RAM_RESULT_FILE" 2>/dev/null
  ) </dev/null >/dev/null 2>&1 3<&- &
  CLEAN_RAM_WORKER_PID=$!

  LAST_ERR="NONE"
  LAST_EVENT="CLEAN_RAM_QUEUED"
}

collect_clean_ram_result() {
  if [ "$CLEAN_RAM_WORKER_PID" -gt 0 ] 2>/dev/null && ! [ -d "/proc/$CLEAN_RAM_WORKER_PID" ]; then
    CLEAN_RAM_WORKER_PID=0
  fi
  [ -f "$CLEAN_RAM_RESULT_FILE" ] || return 1
  cr_proc="${CLEAN_RAM_RESULT_FILE}.proc"
  mv -f "$CLEAN_RAM_RESULT_FILE" "$cr_proc" 2>/dev/null || return 1
  cr_mb=""; cr_procs=""; cr_pkg=""
  IFS='|' read -r cr_mb cr_procs cr_pkg < "$cr_proc" 2>/dev/null
  rm -f "$cr_proc" 2>/dev/null
  [ -n "$cr_mb" ] || [ -n "$cr_procs" ] || [ -n "$cr_pkg" ] || return 1
  case "$cr_mb" in ''|*[!0-9]*) cr_mb=0 ;; esac
  case "$cr_procs" in ''|*[!0-9]*) cr_procs=0 ;; esac
  LAST_CLEAN_RAM_MB="$cr_mb"
  LAST_CLEAN_RAM_PROCS="$cr_procs"
  LAST_CLEAN_RAM_TS="$((LAST_CLEAN_RAM_TS + 1))"
  LAST_ERR="NONE"
  LAST_EVENT="CLEAN_RAM"
  log_i "CleanRAM executed (protected=${cr_pkg:-none}, freedMB=${cr_mb}, procs=${cr_procs}, seq=${LAST_CLEAN_RAM_TS})"
  return 0
}

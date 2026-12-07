# [SHARK-PATCH] shark_rootd.d/50_network.sh — Network Low-Latency, TCP Game Priority & Background Limit
# POSIX sh module (sourced by shark_rootd.sh via '.'; do not execute directly).
# Depends on: 00_common.sh (resolve_pkg_uid), log_i/log_w.
# [SHARK-PATCH] v1.9-overhaul (Fase 8.6): Network Low-Latency, TCP Game Priority & Background Traffic Limit state
NET_LOW_LATENCY_ACTIVE=0
NET_GAME_PRIO_ACTIVE=0
NET_BG_LIMIT_ACTIVE=0
NET_BG_PREV_RESTRICT=""
NET_BG_WHITELIST_UIDS=""
NET_BG_GAME_PKG=""
NET_STOCK_TCP_LOW_LAT=""
NET_STOCK_TCP_FASTOPEN=""
NET_STOCK_TCP_SLOW_START=""
# [SHARK-PATCH] v1.9-overhaul (Fase 8.6): Real HyperOS Network Controls (WLAN Low-Latency, TCP Game Priority, Background Traffic Limit)
apply_net_low_latency() {
  nmode="$1"
  case "$nmode" in
    ON|on|1)
      cmd wifi force-low-latency-mode enabled >/dev/null 2>&1 || cmd wifi force-hi-perf-mode enabled >/dev/null 2>&1
      NET_LOW_LATENCY_ACTIVE=1
      LAST_ERR="NONE"
      LAST_EVENT="NET_LOW_LAT_ON"
      log_i "WLAN Low-Latency Mode ENABLED (cmd wifi force-low-latency-mode)"
      ;;
    OFF|off|0)
      cmd wifi force-low-latency-mode disabled >/dev/null 2>&1
      cmd wifi force-hi-perf-mode disabled >/dev/null 2>&1
      NET_LOW_LATENCY_ACTIVE=0
      LAST_ERR="NONE"
      LAST_EVENT="NET_LOW_LAT_OFF"
      log_i "WLAN Low-Latency Mode DISABLED"
      ;;
    *)
      LAST_ERR="INVALID_NET_CMD"
      log_w "Rejected invalid NET_LOW_LATENCY arg: $nmode"
      return 1
      ;;
  esac
}

apply_net_game_prio() {
  nmode="$1"
  case "$nmode" in
    ON|on|1)
      if [ "$NET_GAME_PRIO_ACTIVE" -eq 0 ]; then
        if [ -z "$NET_STOCK_TCP_LOW_LAT" ] && [ -r /proc/sys/net/ipv4/tcp_low_latency ]; then
          NET_STOCK_TCP_LOW_LAT="$(cat /proc/sys/net/ipv4/tcp_low_latency 2>/dev/null)"
        fi
        if [ -z "$NET_STOCK_TCP_SLOW_START" ] && [ -r /proc/sys/net/ipv4/tcp_slow_start_after_idle ]; then
          NET_STOCK_TCP_SLOW_START="$(cat /proc/sys/net/ipv4/tcp_slow_start_after_idle 2>/dev/null)"
        fi
        if [ -z "$NET_STOCK_TCP_FASTOPEN" ] && [ -r /proc/sys/net/ipv4/tcp_fastopen ]; then
          NET_STOCK_TCP_FASTOPEN="$(cat /proc/sys/net/ipv4/tcp_fastopen 2>/dev/null)"
        fi
      fi
      [ -w /proc/sys/net/ipv4/tcp_low_latency ] && echo 1 > /proc/sys/net/ipv4/tcp_low_latency 2>/dev/null
      [ -w /proc/sys/net/ipv4/tcp_slow_start_after_idle ] && echo 0 > /proc/sys/net/ipv4/tcp_slow_start_after_idle 2>/dev/null
      [ -w /proc/sys/net/ipv4/tcp_fastopen ] && echo 3 > /proc/sys/net/ipv4/tcp_fastopen 2>/dev/null
      NET_GAME_PRIO_ACTIVE=1
      LAST_ERR="NONE"
      LAST_EVENT="NET_GAME_PRIO_ON"
      log_i "Game Data Priority ENABLED (tcp_low_latency=1, slow_start_after_idle=0, tcp_fastopen=3)"
      ;;
    OFF|off|0)
      if [ -w /proc/sys/net/ipv4/tcp_low_latency ]; then
        echo "${NET_STOCK_TCP_LOW_LAT:-0}" > /proc/sys/net/ipv4/tcp_low_latency 2>/dev/null
      fi
      if [ -w /proc/sys/net/ipv4/tcp_slow_start_after_idle ]; then
        echo "${NET_STOCK_TCP_SLOW_START:-1}" > /proc/sys/net/ipv4/tcp_slow_start_after_idle 2>/dev/null
      fi
      if [ -w /proc/sys/net/ipv4/tcp_fastopen ]; then
        echo "${NET_STOCK_TCP_FASTOPEN:-1}" > /proc/sys/net/ipv4/tcp_fastopen 2>/dev/null
      fi
      NET_GAME_PRIO_ACTIVE=0
      LAST_ERR="NONE"
      LAST_EVENT="NET_GAME_PRIO_OFF"
      log_i "Game Data Priority DISABLED (TCP sysctls restored)"
      ;;
    *)
      LAST_ERR="INVALID_NET_CMD"
      log_w "Rejected invalid NET_GAME_PRIO arg: $nmode"
      return 1
      ;;
  esac
}

apply_net_bg_limit() {
  nmode="$1"
  npkg="$2"
  case "$nmode" in
    ON|on|1)
      if [ -n "$npkg" ]; then
        case "$npkg" in
          *[!a-zA-Z0-9._]*)
            LAST_ERR="INVALID_PKG"
            log_w "Rejected invalid package for NET_BG_LIMIT: $npkg"
            return 1
            ;;
        esac
      fi
      if [ "$NET_BG_LIMIT_ACTIVE" -eq 0 ]; then
        cur_r="$(cmd netpolicy get restrict-background 2>/dev/null)"
        case "$cur_r" in
          *enabled*) NET_BG_PREV_RESTRICT="enabled" ;;
          *) NET_BG_PREV_RESTRICT="disabled" ;;
        esac
      fi
      existing_wl=" $(cmd netpolicy list restrict-background-whitelist 2>/dev/null | tr '\r\n' ' ') "
      for p in "$npkg" com.blackshark.gamedock com.blackshark.gamelauncher com.blackshark.gamesupport com.blackshark.stream com.blackshark.gameassistant com.blackshark.performancemaster com.blackshark.screenrecorder com.blackshark.bsaudio com.blackshark.sharktime com.blackshark.wallpaper; do
        [ -z "$p" ] && continue
        u="$(resolve_pkg_uid "$p")" || continue
        case "$existing_wl" in
          *" $u "*) continue ;;
        esac
        case " $NET_BG_WHITELIST_UIDS " in
          *" $u "*) continue ;;
        esac
        if cmd netpolicy add restrict-background-whitelist "$u" >/dev/null 2>&1; then
          NET_BG_WHITELIST_UIDS="${NET_BG_WHITELIST_UIDS}${NET_BG_WHITELIST_UIDS:+ }${u}"
        fi
      done
      cmd netpolicy set restrict-background true >/dev/null 2>&1
      NET_BG_LIMIT_ACTIVE=1
      NET_BG_GAME_PKG="$npkg"
      LAST_ERR="NONE"
      LAST_EVENT="NET_BG_LIMIT_ON"
      log_i "Background Traffic Limit ENABLED (pkg=${npkg:-none}, prev=${NET_BG_PREV_RESTRICT}, wl_added=${NET_BG_WHITELIST_UIDS:-none})"
      ;;
    OFF|off|0)
      if [ "$NET_BG_LIMIT_ACTIVE" -eq 1 ]; then
        if [ "$NET_BG_PREV_RESTRICT" != "enabled" ]; then
          cmd netpolicy set restrict-background false >/dev/null 2>&1
        fi
        for u in $NET_BG_WHITELIST_UIDS; do
          [ -z "$u" ] && continue
          cmd netpolicy remove restrict-background-whitelist "$u" >/dev/null 2>&1
        done
        log_i "Background Traffic Limit DISABLED (restored prev=${NET_BG_PREV_RESTRICT:-disabled}, wl_removed=${NET_BG_WHITELIST_UIDS:-none})"
      fi
      NET_BG_LIMIT_ACTIVE=0
      NET_BG_PREV_RESTRICT=""
      NET_BG_WHITELIST_UIDS=""
      NET_BG_GAME_PKG=""
      LAST_ERR="NONE"
      LAST_EVENT="NET_BG_LIMIT_OFF"
      ;;
    *)
      LAST_ERR="INVALID_NET_CMD"
      log_w "Rejected invalid NET_BG_LIMIT arg: $nmode"
      return 1
      ;;
  esac
}

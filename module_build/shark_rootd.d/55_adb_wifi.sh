# [SHARK-PATCH] shark_rootd.d/55_adb_wifi.sh — Wireless ADB & Security Auto-Off Policies
# POSIX sh module (sourced by shark_rootd.sh via '.'; do not execute directly).
# Depends on: log_i/log_w.
# ==================== v2.0 Onda 1: Wireless ADB (#09), Custom Scripts (#13), Edge-Gesture Lock (#07) ====================
ADB_WIFI_ACTIVE=0
ADB_WIFI_PORT=5555
ADB_WIFI_IP=""
ADB_WIFI_POLICY="SCREEN_OFF"
ADB_WIFI_EXPIRE_TS=0
ADB_WIFI_SCREEN_OFF_TICKS=0
detect_wlan_ip() {
  ip_cand="$(ip -4 addr show wlan0 2>/dev/null | awk '/inet /{print $2; exit}' | cut -d/ -f1)"
  if [ -z "$ip_cand" ]; then
    ip_cand="$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src"){print $(i+1); exit}}')"
  fi
  case "$ip_cand" in
    [0-9]*.[0-9]*.[0-9]*.[0-9]*)
      echo "$ip_cand"
      ;;
    *)
      echo ""
      ;;
  esac
}

apply_adb_wifi_on() {
  req_port="$1"
  [ -z "$req_port" ] && req_port=5555
  case "$req_port" in
    ''|*[!0-9]*) req_port=5555 ;;
  esac
  if [ "$req_port" -lt 1024 ] || [ "$req_port" -gt 65535 ]; then
    req_port=5555
  fi
  cur_ip="$(detect_wlan_ip)"
  if [ -z "$cur_ip" ]; then
    ADB_WIFI_IP=""
    LAST_ERR="NO_WIFI"
    LAST_EVENT="ADB_WIFI_NO_WIFI"
    log_w "ADB_WIFI_ON rejected: no active Wi-Fi IPv4 address"
    return 1
  fi
  cur_adb="$(settings get global adb_enabled 2>/dev/null | tr -d '\r\n')"
  if [ "$cur_adb" != "1" ]; then
    settings put global adb_enabled 1 >/dev/null 2>&1
  fi
  setprop service.adb.tcp.port "$req_port" 2>/dev/null
  stop adbd >/dev/null 2>&1
  sleep 0.2
  start adbd >/dev/null 2>&1
  ADB_WIFI_ACTIVE=1
  ADB_WIFI_PORT="$req_port"
  ADB_WIFI_IP="$cur_ip"
  ADB_WIFI_SCREEN_OFF_TICKS=0
  if [ "$ADB_WIFI_POLICY" = "5MIN" ]; then
    now_s="$(date +%s 2>/dev/null || echo 0)"
    ADB_WIFI_EXPIRE_TS=$((now_s + 300))
  else
    ADB_WIFI_EXPIRE_TS=0
  fi
  LAST_ERR="NONE"
  LAST_EVENT="ADB_WIFI_ON_${req_port}"
  log_i "Wireless ADB ENABLED on ${ADB_WIFI_IP}:${ADB_WIFI_PORT} (policy=${ADB_WIFI_POLICY})"
  return 0
}

apply_adb_wifi_off() {
  reason="${1:-ADB_WIFI_OFF}"
  setprop service.adb.tcp.port -1 2>/dev/null
  stop adbd >/dev/null 2>&1
  sleep 0.2
  start adbd >/dev/null 2>&1
  ADB_WIFI_ACTIVE=0
  ADB_WIFI_EXPIRE_TS=0
  ADB_WIFI_SCREEN_OFF_TICKS=0
  ADB_WIFI_IP="$(detect_wlan_ip)"
  LAST_ERR="NONE"
  LAST_EVENT="$reason"
  log_i "Wireless ADB DISABLED (reason=${reason})"
}

apply_adb_wifi_policy() {
  pol="$1"
  case "$pol" in
    SCREEN_OFF|5MIN|MANUAL)
      ADB_WIFI_POLICY="$pol"
      if [ "$ADB_WIFI_ACTIVE" -eq 1 ]; then
        if [ "$ADB_WIFI_POLICY" = "5MIN" ]; then
          now_s="$(date +%s 2>/dev/null || echo 0)"
          ADB_WIFI_EXPIRE_TS=$((now_s + 300))
        else
          ADB_WIFI_EXPIRE_TS=0
        fi
        ADB_WIFI_SCREEN_OFF_TICKS=0
      fi
      LAST_ERR="NONE"
      LAST_EVENT="ADB_WIFI_POLICY_${pol}"
      log_i "Wireless ADB auto-close policy set to ${pol}"
      ;;
    *)
      LAST_ERR="INVALID_ADB_POLICY"
      log_w "Rejected invalid ADB_WIFI_POLICY: $pol"
      return 1
      ;;
  esac
}

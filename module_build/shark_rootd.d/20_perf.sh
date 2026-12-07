# [SHARK-PATCH] shark_rootd.d/20_perf.sh — CPU/GPU Game Profiles Multi-SoC & GPU Control Panel
# POSIX sh module (sourced by shark_rootd.sh via '.'; do not execute directly).
# Depends on: 00_common.sh (GPU_DEVFREQ_DIR, GPU_VENDOR, sort_freqs_asc, pick_freq_pct, get_default_line), log_i/log_w.
CURRENT_PROFILE="BALANCED"
GPU_TUNER_MODE="STANDARD"
GPU_TUNER_MIN=""
GPU_TUNER_MAX=""
write_cpu_policy_limits() {
  pol="$1"
  target_min="$2"
  target_max="$3"
  stock_min="$4"
  stock_max="$5"
  [ -w "$pol/scaling_min_freq" ] || return
  [ -w "$pol/scaling_max_freq" ] || return
  [ -z "$target_min" ] && target_min="$stock_min"
  [ -z "$target_max" ] && target_max="$stock_max"
  [ "$target_min" -gt "$target_max" ] && target_min="$target_max"

  echo "$stock_min" > "$pol/scaling_min_freq" 2>/dev/null
  echo "$stock_max" > "$pol/scaling_max_freq" 2>/dev/null
  echo "$target_max" > "$pol/scaling_max_freq" 2>/dev/null
  echo "$target_min" > "$pol/scaling_min_freq" 2>/dev/null
}

write_gpu_limits() {
  [ -z "$GPU_DEVFREQ_DIR" ] && return
  [ -w "$GPU_DEVFREQ_DIR/min_freq" ] || return
  [ -w "$GPU_DEVFREQ_DIR/max_freq" ] || return
  target_min="$1"
  target_max="$2"
  stock_min="$3"
  stock_max="$4"
  [ -z "$target_min" ] && target_min="$stock_min"
  [ -z "$target_max" ] && target_max="$stock_max"
  [ "$target_min" -gt "$target_max" ] && target_min="$target_max"

  echo "$stock_min" > "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null
  echo "$stock_max" > "$GPU_DEVFREQ_DIR/max_freq" 2>/dev/null
  echo "$target_max" > "$GPU_DEVFREQ_DIR/max_freq" 2>/dev/null
  echo "$target_min" > "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null
}

MSM_PERF_MIN="/sys/module/msm_performance/parameters/cpu_min_freq"
MSM_PERF_MAX="/sys/module/msm_performance/parameters/cpu_max_freq"
ACTIVE_MSM_MIN=""
ACTIVE_MSM_MAX=""
ACTIVE_CPU_TARGETS=""
ACTIVE_GPU_MIN=""
ACTIVE_GPU_MAX=""

apply_msm_perf_specs() {
  if [ -w "$MSM_PERF_MAX" ] && [ -n "$ACTIVE_MSM_MAX" ]; then
    echo "$ACTIVE_MSM_MAX" > "$MSM_PERF_MAX" 2>/dev/null
  fi
  if [ -w "$MSM_PERF_MIN" ] && [ -n "$ACTIVE_MSM_MIN" ]; then
    echo "$ACTIVE_MSM_MIN" > "$MSM_PERF_MIN" 2>/dev/null
  fi
}

reset_msm_perf_specs() {
  ACTIVE_MSM_MIN=""
  ACTIVE_MSM_MAX=""
  ACTIVE_CPU_TARGETS=""
  ACTIVE_GPU_MIN=""
  ACTIVE_GPU_MAX=""
  if [ -w "$MSM_PERF_MIN" ] || [ -w "$MSM_PERF_MAX" ]; then
    zmin=""
    zmax=""
    for cdir in /sys/devices/system/cpu/cpu[0-9]*; do
      cname="$(basename "$cdir")"
      cnum="${cname#cpu}"
      case "$cnum" in ''|*[!0-9]*) continue ;; esac
      zmin="${zmin}${zmin:+ }${cnum}:0"
      zmax="${zmax}${zmax:+ }${cnum}:4294967295"
    done
    [ -w "$MSM_PERF_MIN" ] && [ -n "$zmin" ] && echo "$zmin" > "$MSM_PERF_MIN" 2>/dev/null
    [ -w "$MSM_PERF_MAX" ] && [ -n "$zmax" ] && echo "$zmax" > "$MSM_PERF_MAX" 2>/dev/null
  fi
}

# [SHARK-PATCH] v1.8.2: Keep Eco/SolarCore/Ludicrous active when Qualcomm perf@2.2-service clears cpu_min_freq after touch boost
enforce_active_profile() {
  if [ "$CURRENT_PROFILE" != "BALANCED" ]; then
    need_reapply=0
    for entry in $ACTIVE_CPU_TARGETS; do
      pname="$(echo "$entry" | cut -d: -f1)"
      tmin="$(echo "$entry" | cut -d: -f2)"
      tmax="$(echo "$entry" | cut -d: -f3)"
      pol="/sys/devices/system/cpu/cpufreq/${pname}"
      [ -d "$pol" ] || continue
      if [ "$CURRENT_PROFILE" = "ECO" ]; then
        cmax="$(cat "$pol/scaling_max_freq" 2>/dev/null)"
        if [ -n "$cmax" ] && [ "$cmax" -gt "$tmax" ] 2>/dev/null; then
          need_reapply=1
          echo "$tmax" > "$pol/scaling_max_freq" 2>/dev/null
        fi
      else
        cmin="$(cat "$pol/scaling_min_freq" 2>/dev/null)"
        if [ -n "$cmin" ] && [ "$cmin" -lt "$tmin" ] 2>/dev/null; then
          need_reapply=1
          echo "$tmin" > "$pol/scaling_min_freq" 2>/dev/null
        fi
      fi
    done
    if [ "$need_reapply" -eq 1 ]; then
      apply_msm_perf_specs
    fi
  fi
  if [ -n "$GPU_DEVFREQ_DIR" ]; then
    if [ "$GPU_TUNER_MODE" = "POWER_SAVING" ] && [ -n "$GPU_TUNER_MAX" ]; then
      cgmax="$(cat "$GPU_DEVFREQ_DIR/max_freq" 2>/dev/null)"
      [ -n "$cgmax" ] && [ "$cgmax" -gt "$GPU_TUNER_MAX" ] 2>/dev/null && echo "$GPU_TUNER_MAX" > "$GPU_DEVFREQ_DIR/max_freq" 2>/dev/null
    elif [ "$GPU_TUNER_MODE" = "HIGH_QUALITY" ] && [ -n "$GPU_TUNER_MIN" ]; then
      cgmin="$(cat "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null)"
      [ -n "$cgmin" ] && [ "$cgmin" -lt "$GPU_TUNER_MIN" ] 2>/dev/null && echo "$GPU_TUNER_MIN" > "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null
    elif [ "$CURRENT_PROFILE" != "BALANCED" ] && [ -n "$ACTIVE_GPU_MIN" ] && [ -n "$ACTIVE_GPU_MAX" ]; then
      if [ "$CURRENT_PROFILE" = "ECO" ]; then
        cgmax="$(cat "$GPU_DEVFREQ_DIR/max_freq" 2>/dev/null)"
        [ -n "$cgmax" ] && [ "$cgmax" -gt "$ACTIVE_GPU_MAX" ] 2>/dev/null && echo "$ACTIVE_GPU_MAX" > "$GPU_DEVFREQ_DIR/max_freq" 2>/dev/null
      else
        cgmin="$(cat "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null)"
        [ -n "$cgmin" ] && [ "$cgmin" -lt "$ACTIVE_GPU_MIN" ] 2>/dev/null && echo "$ACTIVE_GPU_MIN" > "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null
      fi
    elif [ "$AFME_GPU_FLOOR_ACTIVE" -eq 1 ] && [ -n "$AFME_GPU_FLOOR_MIN" ]; then
      cgmin="$(cat "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null)"
      [ -n "$cgmin" ] && [ "$cgmin" -lt "$AFME_GPU_FLOOR_MIN" ] 2>/dev/null && echo "$AFME_GPU_FLOOR_MIN" > "$GPU_DEVFREQ_DIR/min_freq" 2>/dev/null
    fi
  fi
}

apply_game_profile() {
  profile="$1"
  reset_msm_perf_specs
  msm_min_spec=""
  msm_max_spec=""
  cpu_targets=""
  pol_idx=0
  for pol in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -d "$pol" ] || continue
    [ -r "$pol/scaling_available_frequencies" ] || continue
    pname="$(basename "$pol")"
    def="$(get_default_line "CPU_${pname}")"
    [ -z "$def" ] && continue
    stock_min="$(echo "$def" | cut -d: -f1)"
    stock_max="$(echo "$def" | cut -d: -f2)"
    stock_gov="$(echo "$def" | cut -d: -f3)"
    avail_raw="$(cat "$pol/scaling_available_frequencies" 2>/dev/null)"
    [ -z "$avail_raw" ] && continue
    avail_sorted="$(sort_freqs_asc "$avail_raw")"
    rel_cpus="$(cat "$pol/related_cpus" 2>/dev/null)"
    [ -z "$rel_cpus" ] && rel_cpus="${pname#policy}"
    tmin="$stock_min"
    tmax="$stock_max"

    case "$profile" in
      ECO)
        if [ "$pol_idx" -eq 0 ]; then
          tmax="$(pick_freq_pct "$avail_sorted" 75)"
        elif [ "$pol_idx" -eq 1 ]; then
          tmax="$(pick_freq_pct "$avail_sorted" 60)"
        else
          tmax="$(pick_freq_pct "$avail_sorted" 55)"
        fi
        [ -n "$stock_gov" ] && echo "$stock_gov" > "$pol/scaling_governor" 2>/dev/null
        write_cpu_policy_limits "$pol" "$stock_min" "$tmax" "$stock_min" "$stock_max"
        for cid in $rel_cpus; do
          msm_min_spec="${msm_min_spec}${msm_min_spec:+ }${cid}:0"
          msm_max_spec="${msm_max_spec}${msm_max_spec:+ }${cid}:${tmax}"
        done
        ;;
      BALANCED)
        [ -n "$stock_gov" ] && echo "$stock_gov" > "$pol/scaling_governor" 2>/dev/null
        write_cpu_policy_limits "$pol" "$stock_min" "$stock_max" "$stock_min" "$stock_max"
        ;;
      SOLARCORE)
        if [ "$pol_idx" -eq 0 ]; then
          tmin="$(pick_freq_pct "$avail_sorted" 55)"
        elif [ "$pol_idx" -eq 1 ]; then
          tmin="$(pick_freq_pct "$avail_sorted" 35)"
        else
          tmin="$(pick_freq_pct "$avail_sorted" 30)"
        fi
        [ -n "$stock_gov" ] && echo "$stock_gov" > "$pol/scaling_governor" 2>/dev/null
        write_cpu_policy_limits "$pol" "$tmin" "$stock_max" "$stock_min" "$stock_max"
        for cid in $rel_cpus; do
          msm_min_spec="${msm_min_spec}${msm_min_spec:+ }${cid}:${tmin}"
          msm_max_spec="${msm_max_spec}${msm_max_spec:+ }${cid}:4294967295"
        done
        ;;
      LUDICROUS)
        if [ "$pol_idx" -eq 0 ]; then
          tmin="$(pick_freq_pct "$avail_sorted" 70)"
        elif [ "$pol_idx" -eq 1 ]; then
          tmin="$(pick_freq_pct "$avail_sorted" 58)"
        else
          tmin="$(pick_freq_pct "$avail_sorted" 55)"
        fi
        [ -n "$stock_gov" ] && echo "$stock_gov" > "$pol/scaling_governor" 2>/dev/null
        write_cpu_policy_limits "$pol" "$tmin" "$stock_max" "$stock_min" "$stock_max"
        for cid in $rel_cpus; do
          msm_min_spec="${msm_min_spec}${msm_min_spec:+ }${cid}:${tmin}"
          msm_max_spec="${msm_max_spec}${msm_max_spec:+ }${cid}:4294967295"
        done
        ;;
    esac
    cpu_targets="${cpu_targets}${cpu_targets:+ }${pname}:${tmin}:${tmax}"
    pol_idx=$((pol_idx + 1))
  done

  if [ "$profile" != "BALANCED" ]; then
    ACTIVE_MSM_MIN="$msm_min_spec"
    ACTIVE_MSM_MAX="$msm_max_spec"
    ACTIVE_CPU_TARGETS="$cpu_targets"
    apply_msm_perf_specs
  fi

  if [ -n "$GPU_DEVFREQ_DIR" ]; then
    gdef="$(get_default_line "GPU")"
    if [ -n "$gdef" ]; then
      gstock_min="$(echo "$gdef" | cut -d: -f1)"
      gstock_max="$(echo "$gdef" | cut -d: -f2)"
      gstock_gov="$(echo "$gdef" | cut -d: -f3)"
      gavail_raw="$(cat "$GPU_DEVFREQ_DIR/available_frequencies" 2>/dev/null)"
      gavail_sorted="$(sort_freqs_asc "$gavail_raw")"

      case "$profile" in
        ECO)
          gmax="$(pick_freq_pct "$gavail_sorted" 50)"
          [ -n "$gstock_gov" ] && echo "$gstock_gov" > "$GPU_DEVFREQ_DIR/governor" 2>/dev/null
          write_gpu_limits "$gstock_min" "$gmax" "$gstock_min" "$gstock_max"
          ACTIVE_GPU_MIN="$gstock_min"
          ACTIVE_GPU_MAX="$gmax"
          ;;
        BALANCED)
          [ -n "$gstock_gov" ] && echo "$gstock_gov" > "$GPU_DEVFREQ_DIR/governor" 2>/dev/null
          write_gpu_limits "$gstock_min" "$gstock_max" "$gstock_min" "$gstock_max"
          ;;
        SOLARCORE)
          gmin="$(pick_freq_pct "$gavail_sorted" 35)"
          [ -n "$gstock_gov" ] && echo "$gstock_gov" > "$GPU_DEVFREQ_DIR/governor" 2>/dev/null
          write_gpu_limits "$gmin" "$gstock_max" "$gstock_min" "$gstock_max"
          ACTIVE_GPU_MIN="$gmin"
          ACTIVE_GPU_MAX="$gstock_max"
          ;;
        LUDICROUS)
          gmin="$(pick_freq_pct "$gavail_sorted" 70)"
          [ -n "$gstock_gov" ] && echo "$gstock_gov" > "$GPU_DEVFREQ_DIR/governor" 2>/dev/null
          write_gpu_limits "$gmin" "$gstock_max" "$gstock_min" "$gstock_max"
          ACTIVE_GPU_MIN="$gmin"
          ACTIVE_GPU_MAX="$gstock_max"
          ;;
      esac
    fi
  elif [ "$GPU_VENDOR" = "mtk_gpufreqv2" ] && [ -w "/proc/gpufreqv2/fix_target_opp_index" ]; then
    case "$profile" in
      BALANCED)
        echo -1 > /proc/gpufreqv2/fix_target_opp_index 2>/dev/null
        ;;
      LUDICROUS)
        echo 0 > /proc/gpufreqv2/fix_target_opp_index 2>/dev/null
        ;;
    esac
  fi

  CURRENT_PROFILE="$profile"
  LAST_ERR="NONE"
  LAST_EVENT="PROFILE_${profile}"
  log_i "Game Mode applied: ${profile}"
}
# [SHARK-PATCH] v1.9-overhaul (Fase 8.3): GPU Control Panel (Adreno kgsl-3d0 + Devfreq, NEVER touches thermal_pwrlevel)
apply_gpu_tuner() {
  mode="$1"
  kgsl_dir="/sys/class/kgsl/kgsl-3d0"
  gdef="$(get_default_line "GPU")"
  gstock_min=""
  gstock_max=""
  gavail_sorted=""
  if [ -n "$GPU_DEVFREQ_DIR" ] && [ -n "$gdef" ]; then
    gstock_min="$(echo "$gdef" | cut -d: -f1)"
    gstock_max="$(echo "$gdef" | cut -d: -f2)"
    gavail_sorted="$(sort_freqs_asc "$(cat "$GPU_DEVFREQ_DIR/available_frequencies" 2>/dev/null)")"
  fi

  case "$mode" in
    STANDARD|NORMAL|0)
      if [ -d "$kgsl_dir" ]; then
        [ -w "${kgsl_dir}/force_bus_on" ] && echo 0 > "${kgsl_dir}/force_bus_on" 2>/dev/null
        [ -w "${kgsl_dir}/force_clk_on" ] && echo 0 > "${kgsl_dir}/force_clk_on" 2>/dev/null
        [ -w "${kgsl_dir}/force_no_nap" ] && echo 0 > "${kgsl_dir}/force_no_nap" 2>/dev/null
      fi
      GPU_TUNER_MODE="STANDARD"
      GPU_TUNER_MIN=""
      GPU_TUNER_MAX=""
      if [ -n "$GPU_DEVFREQ_DIR" ] && [ -n "$gstock_min" ] && [ -n "$gstock_max" ]; then
        if [ "$CURRENT_PROFILE" = "BALANCED" ]; then
          write_gpu_limits "$gstock_min" "$gstock_max" "$gstock_min" "$gstock_max"
        elif [ -n "$ACTIVE_GPU_MIN" ] && [ -n "$ACTIVE_GPU_MAX" ]; then
          write_gpu_limits "$ACTIVE_GPU_MIN" "$ACTIVE_GPU_MAX" "$gstock_min" "$gstock_max"
        else
          write_gpu_limits "$gstock_min" "$gstock_max" "$gstock_min" "$gstock_max"
        fi
      fi
      LAST_ERR="NONE"
      LAST_EVENT="GPU_STANDARD"
      log_i "GPU Tuner applied: STANDARD"
      ;;
    POWER_SAVING|1)
      if [ -d "$kgsl_dir" ]; then
        [ -w "${kgsl_dir}/force_bus_on" ] && echo 0 > "${kgsl_dir}/force_bus_on" 2>/dev/null
        [ -w "${kgsl_dir}/force_clk_on" ] && echo 0 > "${kgsl_dir}/force_clk_on" 2>/dev/null
        [ -w "${kgsl_dir}/force_no_nap" ] && echo 0 > "${kgsl_dir}/force_no_nap" 2>/dev/null
      fi
      GPU_TUNER_MODE="POWER_SAVING"
      GPU_TUNER_MIN="$gstock_min"
      GPU_TUNER_MAX=""
      if [ -n "$GPU_DEVFREQ_DIR" ] && [ -n "$gavail_sorted" ]; then
        gcap="$(pick_freq_pct "$gavail_sorted" 50)"
        [ -n "$gcap" ] && GPU_TUNER_MAX="$gcap"
        write_gpu_limits "$gstock_min" "${gcap:-$gstock_max}" "$gstock_min" "$gstock_max"
      fi
      LAST_ERR="NONE"
      LAST_EVENT="GPU_POWER_SAVING"
      log_i "GPU Tuner applied: POWER_SAVING (max=${GPU_TUNER_MAX:-stock})"
      ;;
    HIGH_QUALITY|2)
      if [ -d "$kgsl_dir" ]; then
        [ -w "${kgsl_dir}/force_bus_on" ] && echo 1 > "${kgsl_dir}/force_bus_on" 2>/dev/null
        [ -w "${kgsl_dir}/force_clk_on" ] && echo 1 > "${kgsl_dir}/force_clk_on" 2>/dev/null
        [ -w "${kgsl_dir}/force_no_nap" ] && echo 1 > "${kgsl_dir}/force_no_nap" 2>/dev/null
      fi
      GPU_TUNER_MODE="HIGH_QUALITY"
      GPU_TUNER_MIN=""
      GPU_TUNER_MAX="$gstock_max"
      if [ -n "$GPU_DEVFREQ_DIR" ] && [ -n "$gavail_sorted" ]; then
        gfloor="$(pick_freq_pct "$gavail_sorted" 60)"
        [ -n "$gfloor" ] && GPU_TUNER_MIN="$gfloor"
        write_gpu_limits "${gfloor:-$gstock_min}" "$gstock_max" "$gstock_min" "$gstock_max"
      fi
      LAST_ERR="NONE"
      LAST_EVENT="GPU_HIGH_QUALITY"
      log_i "GPU Tuner applied: HIGH_QUALITY (min=${GPU_TUNER_MIN:-stock}, force_no_nap=1)"
      ;;
    *)
      LAST_ERR="INVALID_GPU_TUNER"
      log_w "Rejected invalid GPU Tuner mode: $mode"
      ;;
  esac
}

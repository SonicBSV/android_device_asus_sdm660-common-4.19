#!/vendor/bin/sh
# init.qcom.post_boot.sh — SDM660/SDM636, ядро 4.19 (EAS + uclamp + WALT, cgroup v1)

LOGTAG="post_boot_sdm660"

# Провалы записи видны в logcat: adb logcat -d -s post_boot_sdm660 | grep -E "missing|failed"
write() {
    if [ -e "$1" ]; then
        { echo "$2" > "$1"; } 2>/dev/null || log -t "$LOGTAG" -p w "write failed: $1"
    else
        log -t "$LOGTAG" -p w "missing: $1"
    fi
}
write_str() {
    if [ -e "$1" ]; then
        { printf '%s' "$2" > "$1"; } 2>/dev/null || log -t "$LOGTAG" -p w "write failed: $1"
    else
        log -t "$LOGTAG" -p w "missing: $1"
    fi
}
read_one() { [ -e "$1" ] && cat "$1" 2>/dev/null; }
first_freq() { [ -e "$1" ] && cat "$1" 2>/dev/null | tr ' ' '\n' | sort -n | head -1; }
last_freq()  { [ -e "$1" ] && cat "$1" 2>/dev/null | tr ' ' '\n' | sort -n | tail -1; }

# 1. CPU governor: schedutil, iowait boost выключен
configure_cpu_governor() {
    cpu0_hwmax="$(read_one /sys/devices/system/cpu/cpufreq/policy0/cpuinfo_max_freq)"
    cpu4_hwmax="$(read_one /sys/devices/system/cpu/cpufreq/policy4/cpuinfo_max_freq)"
    cpu0_hwmin="$(read_one /sys/devices/system/cpu/cpufreq/policy0/cpuinfo_min_freq)"
    cpu4_hwmin="$(read_one /sys/devices/system/cpu/cpufreq/policy4/cpuinfo_min_freq)"
    [ -z "$cpu0_hwmin" ] && cpu0_hwmin="$(first_freq /sys/devices/system/cpu/cpufreq/policy0/scaling_available_frequencies)"
    [ -z "$cpu4_hwmin" ] && cpu4_hwmin="$(first_freq /sys/devices/system/cpu/cpufreq/policy4/scaling_available_frequencies)"
    [ -z "$cpu0_hwmax" ] && cpu0_hwmax="$(last_freq  /sys/devices/system/cpu/cpufreq/policy0/scaling_available_frequencies)"
    [ -z "$cpu4_hwmax" ] && cpu4_hwmax="$(last_freq  /sys/devices/system/cpu/cpufreq/policy4/scaling_available_frequencies)"
    [ -z "$cpu0_hwmin" ] && cpu0_hwmin=633600
    [ -z "$cpu4_hwmin" ] && cpu4_hwmin=1113600
    [ -z "$cpu0_hwmax" ] && cpu0_hwmax=1612800
    [ -z "$cpu4_hwmax" ] && cpu4_hwmax=1804800
    log -t "$LOGTAG" -p i "policy0 LITTLE: min=${cpu0_hwmin} max=${cpu0_hwmax}"
    log -t "$LOGTAG" -p i "policy4 BIG:    min=${cpu4_hwmin} max=${cpu4_hwmax}"

    write /sys/devices/system/cpu/cpufreq/policy0/scaling_governor schedutil
    write /sys/devices/system/cpu/cpufreq/policy0/scaling_min_freq "$cpu0_hwmin"
    write /sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq "$cpu0_hwmax"
    write /sys/devices/system/cpu/cpufreq/policy0/schedutil/up_rate_limit_us 500
    write /sys/devices/system/cpu/cpufreq/policy0/schedutil/down_rate_limit_us 20000
    write /sys/devices/system/cpu/cpufreq/policy0/schedutil/iowait_boost_enable 0

    write /sys/devices/system/cpu/cpufreq/policy4/scaling_governor schedutil
    write /sys/devices/system/cpu/cpufreq/policy4/scaling_min_freq "$cpu4_hwmin"
    write /sys/devices/system/cpu/cpufreq/policy4/scaling_max_freq "$cpu4_hwmax"
    write /sys/devices/system/cpu/cpufreq/policy4/schedutil/up_rate_limit_us 500
    write /sys/devices/system/cpu/cpufreq/policy4/schedutil/down_rate_limit_us 40000
    write /sys/devices/system/cpu/cpufreq/policy4/schedutil/iowait_boost_enable 0

    for cpu in /sys/devices/system/cpu/cpu[0-7]; do
        [ -f "$cpu/online" ] && write "$cpu/online" 1
    done
}

# 2. Cpusets (cgroup v1)
configure_cpusets() {
    for g in background system-background restricted foreground foreground_window top-app; do
        write /dev/cpuset/$g/mems 0
    done
    write /dev/cpuset/background/cpus 0-3
    write /dev/cpuset/system-background/cpus 0-3
    write /dev/cpuset/restricted/cpus 0-3
    write /dev/cpuset/foreground/cpus 0-7
    write /dev/cpuset/foreground_window/cpus 0-7
    write /dev/cpuset/top-app/cpus 0-7
}

# 3. WALT (узлы подтверждены в /proc/sys/kernel)
configure_walt() {
    write /proc/sys/kernel/sched_walt_rotate_big_tasks 1
    write /proc/sys/kernel/sched_upmigrate 80
    write /proc/sys/kernel/sched_downmigrate 65
    write /proc/sys/kernel/sched_group_upmigrate 85
    write /proc/sys/kernel/sched_group_downmigrate 70
}

# 4. Core control (busy_up_thres читается как "60 60 60 60": одно число раскладывается на ядра кластера)
configure_core_ctl() {
    if [ -d /sys/devices/system/cpu/cpu0/core_ctl ]; then
        write /sys/devices/system/cpu/cpu0/core_ctl/min_cpus 2
        write /sys/devices/system/cpu/cpu0/core_ctl/max_cpus 4
        write /sys/devices/system/cpu/cpu0/core_ctl/busy_up_thres 60
        write /sys/devices/system/cpu/cpu0/core_ctl/busy_down_thres 30
        write /sys/devices/system/cpu/cpu0/core_ctl/offline_delay_ms 100
        write /sys/devices/system/cpu/cpu0/core_ctl/is_big_cluster 0
    fi
    if [ -d /sys/devices/system/cpu/cpu4/core_ctl ]; then
        write /sys/devices/system/cpu/cpu4/core_ctl/min_cpus 1
        write /sys/devices/system/cpu/cpu4/core_ctl/max_cpus 4
        write /sys/devices/system/cpu/cpu4/core_ctl/busy_up_thres 70
        write /sys/devices/system/cpu/cpu4/core_ctl/busy_down_thres 40
        write /sys/devices/system/cpu/cpu4/core_ctl/offline_delay_ms 200
        write /sys/devices/system/cpu/cpu4/core_ctl/is_big_cluster 1
    fi
}

# 5. Bus DCVS. Имена узлов похожи на чужие SoC: после загрузки смотреть "missing:" в логе
configure_bus_dcvs() {
    for cpubw in /sys/devices/platform/soc/*cpu-cpu-ddr-bw/devfreq/*cpu-cpu-ddr-bw; do
        [ -d "$cpubw" ] || continue
        write_str "$cpubw/governor" "bw_hwmon"
        write "$cpubw/polling_interval" 50
        write "$cpubw/min_freq" 762
        write_str "$cpubw/bw_hwmon/mbps_zones" "762 1571 2086 2929 3879 5163 5931 6881"
        write "$cpubw/bw_hwmon/sample_ms" 4
        write "$cpubw/bw_hwmon/io_percent" 85
        write "$cpubw/bw_hwmon/decay_rate" 100
        write "$cpubw/bw_hwmon/bw_step" 50
        write "$cpubw/bw_hwmon/hist_memory" 20
        write "$cpubw/bw_hwmon/hyst_length" 0
        write "$cpubw/bw_hwmon/down_thres" 80
        write "$cpubw/bw_hwmon/guard_band_mbps" 0
        write "$cpubw/bw_hwmon/up_scale" 250
        write "$cpubw/bw_hwmon/idle_mbps" 1600
    done
    for gpubw in /sys/devices/platform/soc/*gpu-cpu-ddr-bw/devfreq/*gpu-cpu-ddr-bw; do
        [ -d "$gpubw" ] || continue
        write_str "$gpubw/governor" "bw_hwmon"
        write "$gpubw/polling_interval" 50
        write "$gpubw/min_freq" 762
        write_str "$gpubw/bw_hwmon/mbps_zones" "762 1571 2086 2929 3879 5163 5931 6881"
        write "$gpubw/bw_hwmon/sample_ms" 4
        write "$gpubw/bw_hwmon/io_percent" 80
        write "$gpubw/bw_hwmon/decay_rate" 100
        write "$gpubw/bw_hwmon/bw_step" 50
        write "$gpubw/bw_hwmon/hist_memory" 20
        write "$gpubw/bw_hwmon/hyst_length" 0
        write "$gpubw/bw_hwmon/down_thres" 80
        write "$gpubw/bw_hwmon/guard_band_mbps" 0
        write "$gpubw/bw_hwmon/up_scale" 250
        write "$gpubw/bw_hwmon/idle_mbps" 1600
    done
}

# 6. I/O. Запись scheduler/iosched блокирует SELinux (qti_init_shell -> sysfs_io_sched_tuneable),
#    поэтому здесь только read_ahead_kb. Для bfq нужен allow-правило в sepolicy.
configure_storage_io() {
    for b in mmcblk0 mmcblk1; do
        [ -d /sys/block/$b ] && write /sys/block/$b/queue/read_ahead_kb 128
    done
    for dm in /sys/block/dm-*; do
        [ -d "$dm" ] && write "$dm/queue/read_ahead_kb" 128
    done
    [ -d /sys/block/zram0 ] && write /sys/block/zram0/queue/read_ahead_kb 0
}

main() {
    if [ ! -d /sys/devices/system/cpu/cpufreq/policy0 ] || \
       [ ! -d /sys/devices/system/cpu/cpufreq/policy4 ]; then
        log -t "$LOGTAG" -p w "cpufreq policies not present, skipping"
        setprop vendor.post_boot.parsed 1
        exit 0
    fi

    target="$(getprop ro.board.platform)"
    [ -z "$target" ] && target="unknown"

    case "$target" in
        "sdm660" | "sdm636")
            log -t "$LOGTAG" -p i "Starting post_boot (cgroup v1) for platform: $target"
            write /proc/irq/default_smp_affinity ff
            configure_core_ctl
            configure_cpu_governor
            configure_cpusets
            configure_walt
            configure_bus_dcvs
            configure_storage_io
            write /proc/sys/kernel/sched_boost 0
            write /sys/kernel/boot_cdsp/boot 1
            if [ -d /sys/class/remoteproc/remoteproc2 ] || [ -e /sys/kernel/boot_cdsp/boot ]; then
                start vendor.cdsprpcd
                log -t "$LOGTAG" -p i "CDSP present, starting vendor.cdsprpcd"
            else
                log -t "$LOGTAG" -p i "CDSP not present, skipping vendor.cdsprpcd"
            fi
            log -t "$LOGTAG" -p i "post_boot complete for $target"
            ;;
        *)
            log -t "$LOGTAG" -p w "Unknown platform: $target, skipping post_boot"
            ;;
    esac
    setprop vendor.post_boot.parsed 1
}

main

#!/vendor/bin/sh

# ═══════════════════════════════════════════════════════════════
# VM TUNING — UNIVERSAL 3/4/6 GB — ANDROID 13/14
# Optimized for SDM660 + eMMC + LPDDR4x
# ═══════════════════════════════════════════════════════════════

# ═══════════════════════════════════════════════════════════════
# ОПРЕДЕЛЕНИЕ RAM
# ═══════════════════════════════════════════════════════════════
RAM_KB=$(grep MemTotal /proc/meminfo | awk '{print $2}')
RAM_MB=$((RAM_KB / 1024))

# ═══════════════════════════════════════════════════════════════
# ЧИТАЕМ SWAPPINESS ИЗ VENDOR_INIT
# ═══════════════════════════════════════════════════════════════
SWAPPINESS=$(getprop vendor.zram.swappiness)

# ═══════════════════════════════════════════════════════════════
# FALLBACK — СИНХРОНИЗИРОВАНО С VENDOR_INIT.CPP
# Для eMMC хотим АКТИВНО использовать zRAM вместо диска
# ═══════════════════════════════════════════════════════════════
if [ -z "$SWAPPINESS" ]; then
    SWAPPINESS=100    # ← ЕДИНОЕ ЗНАЧЕНИЕ для всех вариантов
    echo "VM-TUNE: Using fallback swappiness=100 for ${RAM_MB}MB" > /dev/kmsg
fi

# ═══════════════════════════════════════════════════════════════
# VFS_CACHE_PRESSURE и EXTRA_FREE по варианту RAM
# Для eMMC: держим больше кэша inode/dentry в памяти
# ═══════════════════════════════════════════════════════════════
if [ $RAM_MB -ge 5000 ]; then
    # 6 GB
    VFS_PRESSURE=60
    EXTRA_FREE=8192
elif [ $RAM_MB -ge 3400 ]; then
    # 4 GB
    VFS_PRESSURE=70
    EXTRA_FREE=6144
else
    # 3 GB
    VFS_PRESSURE=80
    EXTRA_FREE=4096
fi

# ═══════════════════════════════════════════════════════════════
# ПРИМЕНЯЕМ CORE VM PARAMETERS
# ═══════════════════════════════════════════════════════════════
echo "$SWAPPINESS" > /proc/sys/vm/swappiness
echo 0 > /proc/sys/vm/page-cluster          # Критично для zRAM
echo "$VFS_PRESSURE" > /proc/sys/vm/vfs_cache_pressure
echo 0 > /proc/sys/vm/watermark_boost_factor
echo 50 > /proc/sys/vm/watermark_scale_factor
echo "$EXTRA_FREE" > /proc/sys/vm/extra_free_kbytes

# ═══════════════════════════════════════════════════════════════
# DIRTY PAGES — уменьшены для eMMC
# Раньше начинаем сброс = меньше пиковых задержек записи
# ═══════════════════════════════════════════════════════════════
echo 5 > /proc/sys/vm/dirty_background_ratio    # ← было 10
echo 15 > /proc/sys/vm/dirty_ratio                # ← было 20
echo 3000 > /proc/sys/vm/dirty_expire_centisecs
echo 500 > /proc/sys/vm/dirty_writeback_centisecs
echo 0 > /proc/sys/vm/laptop_mode

# ═══════════════════════════════════════════════════════════════
# ОТКЛЮЧАЕМ АГРЕССИВНУЮ COMPACTION
# На SDM660 нагружает слабые A53-ядра
# ═══════════════════════════════════════════════════════════════
if [ -e /proc/sys/vm/compaction_proactiveness ]; then
    echo 0 > /proc/sys/vm/compaction_proactiveness
fi

# Одноразовая compaction при загрузке для чистого старта
echo 1 > /proc/sys/vm/compact_memory 2>/dev/null

# ═══════════════════════════════════════════════════════════════
# ОТКЛЮЧАЕМ KSM (вредит на eMMC устройствах)
# ═══════════════════════════════════════════════════════════════
if [ -e /sys/kernel/mm/ksm/run ]; then
    echo 0 > /sys/kernel/mm/ksm/run
fi

# ═══════════════════════════════════════════════════════════════
# ГОТОВО
# ═══════════════════════════════════════════════════════════════
setprop vendor.zram.ready 1

echo "VM-TUNE: RAM=${RAM_MB}MB swap=$SWAPPINESS vfs=$VFS_PRESSURE extra=${EXTRA_FREE}kb dirty=5/15 [OK]" > /dev/kmsg

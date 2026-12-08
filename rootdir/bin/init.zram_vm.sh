#!/vendor/bin/sh
# VM tuning по объёму ОЗУ: 3 ГБ / 4 ГБ / 6 ГБ (пороги как в libinit)
# $1 — swappiness из libinit (vendor.zram.swappiness); без него берётся профиль ниже

klog() { echo "zram_vm: $*" > /dev/kmsg; }

# Отсутствующий файл пропускаем (старое ядро), ошибку записи (DAC/SELinux) пишем в kmsg
w() {
    [ -e "$1" ] || return 0
    { echo "$2" > "$1"; } 2>/dev/null || klog "write failed: $1"
}

mem_kb=0
while read -r k v _; do
    if [ "$k" = "MemTotal:" ]; then mem_kb=$v; break; fi
done < /proc/meminfo
mem_mb=$((mem_kb / 1024))

if [ "$mem_mb" -ge 5000 ]; then
    vfs=60; swp=60
elif [ "$mem_mb" -ge 3400 ]; then
    vfs=70; swp=80
else
    vfs=80; swp=100
fi

# Значение из libinit приоритетнее, если это число
case "$1" in
    ''|*[!0-9]*) ;;
    *) swp=$1 ;;
esac

w /proc/sys/vm/swappiness "$swp"
w /proc/sys/vm/vfs_cache_pressure "$vfs"
w /proc/sys/vm/page-cluster 0
w /proc/sys/vm/watermark_boost_factor 0
w /proc/sys/vm/watermark_scale_factor 50
w /proc/sys/vm/dirty_background_ratio 5
w /proc/sys/vm/dirty_ratio 15
w /proc/sys/vm/dirty_expire_centisecs 3000
w /proc/sys/vm/dirty_writeback_centisecs 500
w /proc/sys/vm/compaction_proactiveness 0
w /sys/kernel/mm/ksm/run 0

klog "done RAM=${mem_mb}MB swappiness=$swp vfs_cache_pressure=$vfs"
exit 0

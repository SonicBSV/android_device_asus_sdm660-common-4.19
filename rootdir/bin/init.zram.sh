#!/vendor/bin/sh
# init.zram.sh — zram-swap, профили 3/4/6 ГБ (Android 13)
# Аргументы от init: size=<bytes> algo=<name> (из vendor.zram.*)

TB=/vendor/bin/toybox_vendor
ZRAM_DEV=/dev/block/zram0
ZRAM_SYS=/sys/block/zram0

klog() { echo "zram: $*" > /dev/kmsg; }
fail() { klog "FAILED: $*"; exit 1; }

ZRAM_SIZE=""
ZRAM_ALGO=""
for a in "$@"; do
    case "$a" in
        size=*) ZRAM_SIZE=${a#size=} ;;
        algo=*) ZRAM_ALGO=${a#algo=} ;;
    esac
done

# Размер должен быть числом, иначе уйдёт в fallback
case "$ZRAM_SIZE" in
    ''|*[!0-9]*) ZRAM_SIZE=0 ;;
esac

RAM_KB=0
while read -r key val _; do
    [ "$key" = "MemTotal:" ] && { RAM_KB=$val; break; }
done < /proc/meminfo
RAM_MB=$((RAM_KB / 1024))

if [ "$ZRAM_SIZE" = "0" ]; then
    if [ "$RAM_MB" -ge 5000 ]; then
        ZRAM_SIZE=2684354560
    elif [ "$RAM_MB" -ge 3400 ]; then
        ZRAM_SIZE=2147483648
    else
        ZRAM_SIZE=1610612736
    fi
    klog "fallback size for ${RAM_MB}MB RAM"
fi
[ -z "$ZRAM_ALGO" ] && ZRAM_ALGO=lz4

# Узлы гарантирует `wait` в rc, здесь только проверка
[ -e "$ZRAM_SYS/disksize" ] || fail "zram0 sysfs not found"
[ -b "$ZRAM_DEV" ] || fail "$ZRAM_DEV not found"

# Сброс, если уже был активен
"$TB" swapoff "$ZRAM_DEV" 2>/dev/null
{ echo 1 > "$ZRAM_SYS/reset"; } 2>/dev/null

# Порядок важен: алгоритм -> размер -> mkswap -> swapon
{ echo "$ZRAM_ALGO" > "$ZRAM_SYS/comp_algorithm"; } 2>/dev/null \
    || klog "algo $ZRAM_ALGO rejected, using kernel default"
{ echo "$ZRAM_SIZE" > "$ZRAM_SYS/disksize"; } 2>/dev/null || fail "disksize $ZRAM_SIZE"
"$TB" mkswap "$ZRAM_DEV" > /dev/null || fail "mkswap"
"$TB" swapon -p 32767 "$ZRAM_DEV" || fail "swapon"

klog "OK RAM=${RAM_MB}MB size=${ZRAM_SIZE}B algo=$ZRAM_ALGO"

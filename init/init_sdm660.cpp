/*
 * ASUS X00TD/X01BD (sdm660-common) — libinit, Syberia-T (Android 13)
 * RAM-профили: 3 / 4 / 6 ГБ
 */

#include <cstdint>
#include <cstring>
#include <fstream>
#include <string>

#include <sys/sysinfo.h>

#include <android-base/logging.h>
#include <android-base/properties.h>

#define _REALLY_INCLUDE_SYS__SYSTEM_PROPERTIES_H_
#include <sys/_system_properties.h>

#include "property_service.h"
#include "vendor_init.h"

struct RamProfile {
    const char* name;

    /* Dalvik */
    const char* heapstartsize;
    const char* heapgrowthlimit;
    const char* heapsize;
    const char* heaptargetutilization;
    const char* heapminfree;
    const char* heapmaxfree;

    /* ZRAM */
    const char* zram_size;
    const char* swappiness;

    /* LMKD */
    const char* psi_partial_stall_ms;
    const char* psi_complete_stall_ms;
    const char* thrashing_limit;
    const char* thrashing_limit_decay;
    const char* kill_heaviest_task;
    const char* kill_timeout_ms;
    const char* filecache_min_kb;
};

static const RamProfile kProfile6GB = {
    "6GB",
    "16m", "256m", "512m", "0.5", "8m", "48m",
    "2684354560", "60",                 // zram 2.5 ГБ, swappiness 60
    "100", "700", "60", "20", "false", "100", "153600",
};

static const RamProfile kProfile4GB = {
    "4GB",
    "8m", "256m", "512m", "0.6", "4m", "32m",
    "2147483648", "80",                 // zram 2 ГБ, swappiness 80
    "80", "600", "50", "15", "true", "80", "102400",
};

static const RamProfile kProfile3GB = {
    "3GB",
    "8m", "192m", "384m", "0.75", "2m", "8m",   // TODO: сверить с phone-xxhdpi-3072-dalvik-heap.mk
    "1610612736", "100",                // zram 1.5 ГБ, swappiness 100
    "70", "500", "30", "10", "true", "50", "51200",
};

static void property_override(const char* prop, const char* value, bool add = true)
{
    prop_info* pi = (prop_info*)__system_property_find(prop);
    if (pi) {
        __system_property_update(pi, value, strlen(value));
    } else if (add) {
        __system_property_add(prop, strlen(prop), value, strlen(value));
    }
}

/* MemTotal из sysinfo; при ошибке берём самый консервативный (3 ГБ) профиль.
 * Пороги: 3ГБ-модель показывает ~2699 МБ (проверено), для 4/6 ГБ значения не измерены. */
static const RamProfile& select_profile()
{
    struct sysinfo si {};
    long ram_mb = 0;
    if (sysinfo(&si) == 0)
        ram_mb = (long)(((uint64_t)si.totalram * si.mem_unit) >> 20);

    LOG(INFO) << "SDM660-X00TD/X01BD: detected RAM " << ram_mb << " MB";

    if (ram_mb >= 5000) return kProfile6GB;
    if (ram_mb >= 3400) return kProfile4GB;
    return kProfile3GB;
}

static void set_ram_variant(const RamProfile& p)
{
    property_override("ro.vendor.ram.variant", p.name);
    /* Совместимость: убрать после проверки, что читателей нет (grep ro.boot.hardware.ram) */
    property_override("ro.boot.hardware.ram", p.name);
}

static void detect_nfc()
{
    /* Без ожидания: init однопоточный, а драйвер ядра либо уже создал узел, либо нет. */
    std::ifstream f("/proc/NFC_CHECK");
    std::string line;
    bool nfc = f.good() && std::getline(f, line) &&
               line.find("SUPPORTED") != std::string::npos &&
               line.find("NOT") == std::string::npos &&
               line.find("UNSUPPORTED") == std::string::npos;

    property_override("ro.hq.support.nfc", nfc ? "1" : "0");
    property_override("ro.boot.product.hardware.sku", nfc ? "NFC" : "");
    property_override("persist.sys.nfc.supported", nfc ? "true" : "false");
    LOG(INFO) << "NFC: " << (nfc ? "detected" : "not detected");
}

static void set_dalvik_properties(const RamProfile& p)
{
    property_override("dalvik.vm.heapstartsize", p.heapstartsize);
    property_override("dalvik.vm.heapgrowthlimit", p.heapgrowthlimit);
    property_override("dalvik.vm.heapsize", p.heapsize);
    property_override("dalvik.vm.heaptargetutilization", p.heaptargetutilization);
    property_override("dalvik.vm.heapminfree", p.heapminfree);
    property_override("dalvik.vm.heapmaxfree", p.heapmaxfree);
    property_override("dalvik.vm.dex2oat-threads", "4");
    property_override("dalvik.vm.dex2oat-minidebuginfo", "false");
    property_override("dalvik.vm.minidebuginfo", "false");
}

static void set_zram_properties(const RamProfile& p)
{
    /* Значения подставляет init в аргументы сервисов zram_config / zram_vm_tune
     * (см. init.zram.rc). Сами скрипты свойства не читают. Writeback исключён. */
    property_override("vendor.zram.size", p.zram_size);
    property_override("vendor.zram.swappiness", p.swappiness);
    property_override("vendor.zram.comp_algorithm", "lz4");
}

static void set_lmkd_properties(const RamProfile& p)
{
    if (std::ifstream("/proc/pressure/memory").good()) {
        property_override("ro.lmk.use_psi", "true");
        property_override("ro.lmk.use_minfree_levels", "false");
        LOG(INFO) << "LMKD: PSI available";
    } else {
        property_override("ro.lmk.use_psi", "false");
        property_override("ro.lmk.use_minfree_levels", "true");
        LOG(WARNING) << "LMKD: PSI not available, falling back to minfree";
    }

    property_override("ro.lmk.psi_partial_stall_ms", p.psi_partial_stall_ms);
    property_override("ro.lmk.psi_complete_stall_ms", p.psi_complete_stall_ms);
    property_override("ro.lmk.thrashing_limit", p.thrashing_limit);
    property_override("ro.lmk.thrashing_limit_decay", p.thrashing_limit_decay);
    property_override("ro.lmk.kill_heaviest_task", p.kill_heaviest_task);
    property_override("ro.lmk.kill_timeout_ms", p.kill_timeout_ms);
    property_override("ro.lmk.filecache_min_kb", p.filecache_min_kb);
    property_override("ro.lmk.stall_limit_critical", "50");
}

static void set_performance_properties()
{
    property_override("debug.sf.latch_unsignaled", "0");
    property_override("debug.sf.disable_backpressure", "0");
    property_override("debug.sf.enable_gl_backpressure", "1");
    property_override("debug.hwui.renderer", "skiagl");
    property_override("renderthread.skia.reduceopstasksplitting", "true");

    /* persist.* из libinit ненадёжен (его перекроет значение из /data/property).
     * TODO: перенести в device.mk. Отключает traced, то есть системную трассировку Perfetto. */
    property_override("persist.traced.enable", "0");
}

void vendor_load_properties()
{
    const RamProfile& p = select_profile();

    set_ram_variant(p);
    detect_nfc();
    set_dalvik_properties(p);
    set_zram_properties(p);
    set_lmkd_properties(p);
    set_performance_properties();

    LOG(INFO) << "SDM660-X00TD/X01BD: vendor properties loaded for " << p.name << " variant";
}

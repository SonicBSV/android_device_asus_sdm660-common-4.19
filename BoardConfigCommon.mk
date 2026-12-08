#
# Copyright (C) 2020 The LineageOS Project
#
# SPDX-License-Identifier: Apache-2.0
#

BOARD_VENDOR := asus
VENDOR_PATH  := device/asus/sdm660-common

# ============================================================
# Архитектура процессора
# ============================================================

# 64-bit primary (Kryo 260 Gold ≈ Cortex-A73)
TARGET_ARCH                := arm64
TARGET_ARCH_VARIANT        := armv8-a
TARGET_CPU_ABI             := arm64-v8a
TARGET_CPU_VARIANT         := generic
TARGET_CPU_VARIANT_RUNTIME := cortex-a73

# 32-bit secondary (Kryo 260 Silver ≈ Cortex-A73)
TARGET_2ND_ARCH                := arm
TARGET_2ND_ARCH_VARIANT        := armv8-a
TARGET_2ND_CPU_ABI             := armeabi-v7a
TARGET_2ND_CPU_VARIANT         := generic
TARGET_2ND_CPU_VARIANT_RUNTIME := cortex-a53

# ============================================================
# SOONG_CONFIG для hardware/qcom-caf/sdm660/audio (namespace qtiaudio)
# ============================================================

BOARD_SUPPORTS_OPENSOURCE_STHAL := true

SOONG_CONFIG_NAMESPACES += qtiaudio
SOONG_CONFIG_qtiaudio += \
    feature_extended_compress_format \
    feature_gef_support \
    feature_gki \
    feature_hdmi_passthrough \
    feature_hw_accelerated_effects \
    feature_instance_id \
    feature_maxx_audio \
    feature_proxy_device \
    feature_sound_trigger \
    feature_ssr \
    feature_tfa98xx_amplifier

# Из вашего BoardConfig.mk
SOONG_CONFIG_qtiaudio_feature_tfa98xx_amplifier     := true
SOONG_CONFIG_qtiaudio_feature_sound_trigger         := true
SOONG_CONFIG_qtiaudio_feature_gef_support           := true
SOONG_CONFIG_qtiaudio_feature_hdmi_passthrough      := true
SOONG_CONFIG_qtiaudio_feature_gki                   := false
SOONG_CONFIG_qtiaudio_feature_instance_id           := false

# Фичи, зависящие от TARGET_USES_AOSP_FOR_AUDIO
ifneq ($(TARGET_USES_AOSP_FOR_AUDIO), true)
  SOONG_CONFIG_qtiaudio_feature_ssr                      := true
  SOONG_CONFIG_qtiaudio_feature_extended_compress_format := true
  SOONG_CONFIG_qtiaudio_feature_proxy_device             := true
  SOONG_CONFIG_qtiaudio_feature_hw_accelerated_effects   := false
  SOONG_CONFIG_qtiaudio_feature_maxx_audio               := false
else
  SOONG_CONFIG_qtiaudio_feature_ssr                      := false
  SOONG_CONFIG_qtiaudio_feature_extended_compress_format := false
  SOONG_CONFIG_qtiaudio_feature_proxy_device             := false
  SOONG_CONFIG_qtiaudio_feature_hw_accelerated_effects   := false
  SOONG_CONFIG_qtiaudio_feature_maxx_audio               := false
endif


# ============================================================
# Загрузчик
# ============================================================

TARGET_NO_BOOTLOADER := true
TARGET_NO_RECOVERY   := false   # A-only с отдельным recovery разделом

# Build
BUILD_BROKEN_DUP_RULES := true
BUILD_BROKEN_DUP_SYSPROP := true

# ============================================================
# Камера
# ============================================================

# SDM660/636 camera HAL работает только в 32-bit режиме
BOARD_QTI_CAMERA_32BIT_ONLY := true

# ============================================================
# Дисплей
# ============================================================

TARGET_SCREEN_DENSITY              := 440
TARGET_USES_GRALLOC1               := true
TARGET_USES_GRALLOC4               := true
TARGET_USES_HWC2                   := true
TARGET_USES_ION                    := true
TARGET_USES_QTI_MAPPER_2_0         := true
TARGET_USES_QTI_MAPPER_EXTENSIONS_1_1 := true


# ============================================================
# Файловая система
# ============================================================

TARGET_FS_CONFIG_GEN := $(VENDOR_PATH)/config.fs


# ============================================================
# FM-радио (Qualcomm Cherokee SoC)
# ============================================================

#BOARD_HAS_QCA_FM_SOC := cherokee
#BOARD_HAVE_QCOM_FM   := true

# ============================================================
# GPS
# ============================================================

BOARD_VENDOR_QCOM_GPS_LOC_API_HARDWARE := default

# ============================================================
# HIDL / VINTF манифесты
# ============================================================

DEVICE_MANIFEST_FILE := $(VENDOR_PATH)/manifest.xml
DEVICE_MATRIX_FILE                        := $(VENDOR_PATH)/compatibility_matrix.xml
DEVICE_FRAMEWORK_COMPATIBILITY_MATRIX_FILE := \
    $(VENDOR_PATH)/framework_compatibility_matrix.xml

# ODM манифест для SKU с NFC
#ODM_MANIFEST_SKUS      += NFC
#ODM_MANIFEST_NFC_FILES := $(VENDOR_PATH)/manifest_nfc.xml


# ============================================================
# HWUI
# ============================================================

HWUI_COMPILE_FOR_PERF := true


# ============================================================
# Init
# ============================================================

$(call soong_config_set,libinit,vendor_init_lib,//$(VENDOR_PATH):libinit_sdm660)


# =============================================================================
# Kernel Configuration - ASUS(SDM660) - Release Build
# =============================================================================

# Kernel Boot Header
BOARD_BOOT_HEADER_VERSION := 1
BOARD_MKBOOTIMG_ARGS += --header_version $(BOARD_BOOT_HEADER_VERSION)

# Kernel Cmdline
BOARD_KERNEL_CMDLINE := androidboot.hardware=qcom
BOARD_KERNEL_CMDLINE += msm_rtb.filter=0x37
BOARD_KERNEL_CMDLINE += ehci-hcd.park=3
BOARD_KERNEL_CMDLINE += service_locator.enable=1
BOARD_KERNEL_CMDLINE += usbcore.autosuspend=7
BOARD_KERNEL_CMDLINE += lpm_levels.sleep_disabled=1
BOARD_KERNEL_CMDLINE += loop.max_part=7

# Убрать для релиза:
# user_debug=31          - debug флаг
# sched_enable_hmp=1     - устарело в 4.19 (WALT)
# sched_enable_power_aware=1 - устарело в 4.19
# printk.devkmsg=on      - лишний вывод
# console=ttyMSM0,...    - только для debug

# SELinux - ТОЛЬКО enforcing для релиза
# НИКОГДА не раскомментировать в релизе:
# BOARD_KERNEL_CMDLINE += androidboot.selinux=permissive

# Kernel Architecture
BOARD_KERNEL_BASE        := 0x00000000
BOARD_KERNEL_PAGESIZE    := 4096
BOARD_KERNEL_IMAGE_NAME  := Image.gz-dtb

# Kernel Source
TARGET_KERNEL_SOURCE  := kernel/asus/sdm660

# Toolchain - Clang + LLD
KERNEL_CC              := CC=clang
KERNEL_LD              := LD=ld.lld
#TARGET_KERNEL_CLANG_VERSION := r563880c

# Clang дополнительные флаги для релиза
TARGET_KERNEL_CLANG_COMPILE := true
TARGET_KERNEL_CROSS_COMPILE_PREFIX := aarch64-linux-gnu-

# LTO через Clang
KERNEL_EXTRA_FLAGS := \
    LOCALVERSION="-Ratibor_LTS_ReBased" \
    LTO=thin

# Дополнительные оптимизации линковщика
KERNEL_EXTRA_FLAGS += \
    AR=llvm-ar \
    NM=llvm-nm \
    OBJCOPY=llvm-objcopy \
    OBJDUMP=llvm-objdump \
    STRIP=llvm-strip \
    OBJSIZE=llvm-size \
    READELF=llvm-readelf \
    HOSTAR=llvm-ar \
    HOSTNM=llvm-nm

# Build Info
TARGET_KERNEL_BUILD_HOST := beastmachine
TARGET_KERNEL_BUILD_USER := SonicBSV

# Retrofit super metadata lives on the existing physical system partition.
BOARD_KERNEL_CMDLINE += androidboot.super_partition=system

# ============================================================
# LMKD
# ============================================================

TARGET_LMKD_STATS_LOG := true


# ============================================================
# Metadata раздел
# ============================================================

BOARD_USES_METADATA_PARTITION := true
BOARD_METADATAIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_METADATAIMAGE_PARTITION_SIZE := 67108864       #  64 MiB

# ============================================================
# Разделы (partition layout)
# ============================================================

# Размер блока = BOARD_KERNEL_PAGESIZE * 64
BOARD_FLASH_BLOCK_SIZE := 262144

BOARD_BOOTIMAGE_PARTITION_SIZE     := 67108864       #  64 MiB
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 67108864       #  64 MiB
BOARD_CACHEIMAGE_PARTITION_SIZE    := 367001600      # 350 MiB

BOARD_SYSTEMIMAGE_JOURNAL_SIZE     := 0

BOARD_CACHEIMAGE_FILE_SYSTEM_TYPE      := ext4
BOARD_ODMIMAGE_FILE_SYSTEM_TYPE        := ext4
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE    := ext4
BOARD_SYSTEMIMAGE_PARTITION_TYPE       := ext4
BOARD_SYSTEM_EXTIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE     := ext4

# ---- Super partition block devices ----
BOARD_SUPER_PARTITION_BLOCK_DEVICES := system vendor
BOARD_SUPER_PARTITION_METADATA_DEVICE := system
BOARD_SUPER_PARTITION_SIZE := 5133828096
BOARD_SUPER_PARTITION_SYSTEM_DEVICE_SIZE := 4294967296
BOARD_SUPER_PARTITION_VENDOR_DEVICE_SIZE := 838860800

# ---- Dynamic partitions ----
BOARD_SUPER_PARTITION_GROUPS := qti_dynamic_partitions
BOARD_QTI_DYNAMIC_PARTITIONS_PARTITION_LIST := odm product system system_ext vendor
BOARD_QTI_DYNAMIC_PARTITIONS_SIZE := 5129633792 # (BOARD_SUPER_PARTITION_SIZE - 4194304) 4MiB overhead

# Match the vendor reservation guard so WITHOUT_RESERVED_SIZE remains effective.
ifeq (,$(filter true, $(WITHOUT_RESERVED_SIZE) $(WITH_GAPPS)))
BOARD_PRODUCTIMAGE_PARTITION_RESERVED_SIZE := 1000000000
endif

include vendor/lineage/config/BoardConfigReservedSize.mk

TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true
TARGET_COPY_OUT_ODM        := odm
TARGET_COPY_OUT_PRODUCT    := product
TARGET_COPY_OUT_SYSTEM_EXT := system_ext
TARGET_COPY_OUT_VENDOR     := vendor

# Не используем A/B OTA
AB_OTA_UPDATER := false


# ============================================================
# Платформа
# ============================================================

TARGET_ENFORCES_QSSI   := true
BOARD_USES_QCOM_HARDWARE := true


# ============================================================
# Свойства системы
# ============================================================

TARGET_PRODUCT_PROP += $(VENDOR_PATH)/properties/product.prop
TARGET_SYSTEM_PROP  += $(VENDOR_PATH)/properties/system.prop
TARGET_VENDOR_PROP  += $(VENDOR_PATH)/properties/vendor.prop


# ============================================================
# Recovery
# ============================================================

TARGET_RECOVERY_FSTAB         := $(VENDOR_PATH)/rootdir/etc/fstab.qcom
TARGET_RECOVERY_PIXEL_FORMAT  := RGBX_8888
TARGET_RECOVERY_UPDATER_LIBS  := librecovery_updater_asus
TARGET_RELEASETOOLS_EXTENSIONS := $(VENDOR_PATH)

# Evaluate after device configuration, as the previous Android.mk did.
SOONG_CONFIG_NAMESPACES += asus_recovery
SOONG_CONFIG_asus_recovery += uses_bootdevice_path
SOONG_CONFIG_asus_recovery_uses_bootdevice_path = $(if $(TARGET_PLATFORM_DEVICE_BASE),true,false)


# ============================================================
# RIL
# ============================================================

ENABLE_VENDOR_RIL_SERVICE := true


# ============================================================
# SELinux
# ============================================================

include device/qcom/sepolicy-legacy-um/SEPolicy.mk
include device/lineage/sepolicy/libperfmgr/sepolicy.mk

BOARD_VENDOR_SEPOLICY_DIRS += \
    $(VENDOR_PATH)/sepolicy/vendor

SYSTEM_EXT_PUBLIC_SEPOLICY_DIRS += \
    $(VENDOR_PATH)/sepolicy/public

SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += \
    $(VENDOR_PATH)/sepolicy/private


# ============================================================
# Shipping API level (GRF / Vendor Freeze)
# ============================================================

# Устройство изначально поставлялось с Android 8.1 (API 27)
# Vendor freeze зафиксирован на уровне Android 14 (API 34)
BOARD_SHIPPING_API_LEVEL := 34


# ============================================================
# Soong namespaces
# ============================================================

PRODUCT_SOONG_NAMESPACES += $(VENDOR_PATH)


# ============================================================
# USB
# ============================================================

TARGET_QTI_USB_SUPPORTS_AUDIO_ACCESSORY := true


# ============================================================
# Vendor Security Patch
# ============================================================

VENDOR_SECURITY_PATCH := 2025-01-05

# ============================================================
# Wi-Fi
# ============================================================

BOARD_HAS_QCOM_WLAN    := true
BOARD_WLAN_DEVICE      := qcwcn
WIFI_DRIVER_DEFAULT    := qca_cld3

# Драйвер управления состоянием
WIFI_DRIVER_STATE_CTRL_PARAM := "/dev/wlan"
WIFI_DRIVER_STATE_ON         := "ON"
WIFI_DRIVER_STATE_OFF        := "OFF"

# WPA Supplicant
BOARD_WPA_SUPPLICANT_DRIVER      := NL80211
BOARD_WPA_SUPPLICANT_PRIVATE_LIB := lib_driver_cmd_$(BOARD_WLAN_DEVICE)
WPA_SUPPLICANT_VERSION           := VER_0_8_X

# HostAPD (точка доступа)
BOARD_HOSTAPD_DRIVER      := NL80211
BOARD_HOSTAPD_PRIVATE_LIB := lib_driver_cmd_$(BOARD_WLAN_DEVICE)

# HIDL / двойной интерфейс
WIFI_HIDL_FEATURE_DUAL_INTERFACE           := true
WIFI_HIDL_UNIFIED_SUPPLICANT_SERVICE_RC_ENTRY := true

# Стандарты 802.11
CONFIG_ACS        := true
CONFIG_IEEE80211AC := true


# ============================================================
# Vendor blobs (должен быть последним)
# ============================================================

include vendor/asus/sdm660-common/BoardConfigVendor.mk

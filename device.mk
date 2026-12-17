#
# Copyright (C) 2017 The LineageOS Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#

# Also get non-open-source specific aspects if available
$(call inherit-product-if-exists, vendor/samsung/kminilte/kminilte-vendor.mk)

# microG + F-Droid (prebuilt APKs under vendor/partner_gms)
$(call inherit-product-if-exists, vendor/partner_gms/products/fi.mk)

LOCAL_PATH := device/samsung/kminilte

PRODUCT_SOONG_NAMESPACES += $(LOCAL_PATH)

# Overlays
DEVICE_PACKAGE_OVERLAYS += $(LOCAL_PATH)/overlay

# Device uses high-density artwork where available
PRODUCT_AAPT_CONFIG := normal hdpi xhdpi
PRODUCT_AAPT_PREF_CONFIG := xhdpi

# Boot animation
TARGET_SCREEN_HEIGHT := 1280
TARGET_SCREEN_WIDTH := 720
TARGET_BOOTANIMATION_HALF_RES := true

# Ramdisk
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/fstab.universal3470:$(TARGET_COPY_OUT_VENDOR)/etc/fstab.universal3470 \
    $(LOCAL_PATH)/rootdir/etc/fstab.universal3470:$(TARGET_COPY_OUT_RAMDISK)/fstab.universal3470 \
    $(LOCAL_PATH)/rootdir/etc/init.universal3470.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.universal3470.rc \
    $(LOCAL_PATH)/rootdir/etc/init.universal3470.usb.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.universal3470.usb.rc \
    $(LOCAL_PATH)/rootdir/etc/init.wifi.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.wifi.rc \
    $(LOCAL_PATH)/rootdir/etc/ueventd.universal3470.rc:$(TARGET_COPY_OUT_VENDOR)/ueventd.rc \
    $(LOCAL_PATH)/rootdir/etc/loggy.sh:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/loggy.sh \
    $(LOCAL_PATH)/rootdir/etc/dcimscan.sh:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/dcimscan.sh

# Audio
USE_CUSTOM_AUDIO_POLICY := 1
USE_XML_AUDIO_POLICY_CONF := 1
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/audio/audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/audio_policy_volumes.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_volumes.xml \
    frameworks/av/services/audiopolicy/config/default_volume_tables.xml:$(TARGET_COPY_OUT_VENDOR)/etc/default_volume_tables.xml \
    frameworks/av/services/audiopolicy/config/a2dp_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/a2dp_audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/usb_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/usb_audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/r_submix_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/r_submix_audio_policy_configuration.xml

# APEX
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/ld.config.txt:$(TARGET_COPY_OUT_SYSTEM)/etc/swcodec/ld.config.txt

# Camera
# full_base_telephony.mk does not pull in handheld_product.mk, so Camera2
# must be listed explicitly to ship a camera app in the image.
PRODUCT_PACKAGES += \
    Camera2

# Keylayouts
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/keylayout/sec_touchkey.kl:system/usr/keylayout/sec_touchkey.kl

# Lights
PRODUCT_PACKAGES += \
    android.hardware.light@2.0-impl \
    lights.exynos3

# Power
# power.exynos3 blob corrupts the heap (BatteryStatsWorker je_free crash).
# Generic AOSP service wraps power.default.so (no-op stub) — registers IPower
# so BatteryStatsService picks the clean "power HAL" path without rail stats.
PRODUCT_PACKAGES += \
    android.hardware.power@1.0-service \
    android.hardware.power@1.0-impl

# IR
PRODUCT_PACKAGES += \
    consumerir.universal3470 \
    android.hardware.ir@1.0-impl \
    android.hardware.ir@1.0-service

# Display
# hwcomposer.exynos3 is our own hwc2 composer (hardware/samsung_slsi-cm/
# exynos3470/libhwc2) — primary composer, found via ro.board.platform=exynos3.
# hwcomposer.exynos3470 is the proprietary hwc1 blob with the query() patch
# applied to a build-time copy (rule in vendor/samsung/kminilte/Android.mk);
# it ships as inert fallback — the HAL loader only picks it up (via
# ro.arch=exynos3470) when hwcomposer.exynos3.so is absent.
PRODUCT_PACKAGES += \
    hwcomposer.exynos3 \
    hwcomposer.exynos3470

# Sensors
PRODUCT_PACKAGES += \
    android.hardware.sensors@1.0-impl \
    sensors.universal3470

# Vibrator
PRODUCT_PACKAGES += \
    android.hardware.vibrator@1.0-impl

# USB HAL
PRODUCT_PACKAGES += \
    android.hardware.usb@1.0-service.basic

# Fingerprint
PRODUCT_PACKAGES += \
    fingerprint.universal3470 \
    ValidityService \
    android.hardware.biometrics.fingerprint@2.1-service

# Media config
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/media/media_codecs.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs.xml \
    $(LOCAL_PATH)/media/media_codecs_performance.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_performance.xml  \
    $(LOCAL_PATH)/media/media_profiles_V1_0.xml::$(TARGET_COPY_OUT_VENDOR)/etc//media_profiles_V1_0.xml

# Priv-app Whitelist
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/permissions/privapp-permissions-kminilte.xml:system/etc/permissions/privapp-permissions-kminilte.xml

# NFC
PRODUCT_PACKAGES += \
    NfcNci \
    Tag \
    android.hardware.nfc@1.0-impl

PRODUCT_COPY_FILES += \
        $(LOCAL_PATH)/nfc/libnfc-sec-hal.conf:system/etc/libnfc-sec-hal.conf \
	$(LOCAL_PATH)/nfc/libnfc-nci.conf:$(TARGET_COPY_OUT_VENDOR)/etc/libnfc-nci.conf

# Radio
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/sbin/cbd:root/sbin/cbd

# SSWAP
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/sbin/sswap:root/sbin/sswap

# Permissions
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.consumerir.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.consumerir.xml \
    frameworks/native/data/etc/android.hardware.nfc.hce.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.nfc.hce.xml \
    frameworks/native/data/etc/android.hardware.nfc.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.nfc.xml \
    frameworks/native/data/etc/com.android.nfc_extras.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/com.android.nfc_extras.xml \
    frameworks/native/data/etc/android.hardware.sensor.accelerometer.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.accelerometer.xml \
    frameworks/native/data/etc/android.hardware.sensor.compass.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.compass.xml \
    frameworks/native/data/etc/android.hardware.sensor.proximity.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.proximity.xml \
    frameworks/native/data/etc/android.hardware.sensor.gyroscope.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.gyroscope.xml \
    frameworks/native/data/etc/android.hardware.sensor.light.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.light.xml \
    frameworks/native/data/etc/android.hardware.sensor.stepdetector.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.stepdetector.xml \
    frameworks/native/data/etc/android.hardware.sensor.stepcounter.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.stepcounter.xml \
    frameworks/native/data/etc/android.hardware.sensor.heartrate.ecg.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.heartrate.ecg.xml \
    frameworks/native/data/etc/android.hardware.sensor.heartrate.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.heartrate.xml \
    frameworks/native/data/etc/android.hardware.fingerprint.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.fingerprint.xml

# Extended settings
PRODUCT_PACKAGES += \
    AriesParts \
    DockAudio

PRODUCT_PROPERTY_OVERRIDES += \
    persist.sys.isUsbOtgEnabled=true

# ADB
PRODUCT_DEFAULT_PROPERTY_OVERRIDES += \
    ro.adb.secure=0

# Doze
PRODUCT_PACKAGES += \
    SamsungDoze

# WebView ES2-fallback patch (Mali-400 MP4 is GLES2-only; Chromium >=154
# hard-disables the ES2 fallback on Android -> software raster).
# NOPs the allow_es_version_fallback branch inside the STORED
# libwebviewchromium.so of the prebuilt webview.apk. Idempotent and
# version-agnostic (branch found by producer->consumer scan, see
# vendor/samsung/kminilte/patches/patch_webview_es2.sh).
# The build re-signs the apk with
# the default system cert, so no signing is needed at patch time.
WV_ES2_PATCH_RC := $(shell python3 vendor/samsung/kminilte/patches/patch_webview_es2.py \
    external/chromium-webview/prebuilt/arm/webview.apk >/dev/null 2>&1; echo $$?)
ifneq ($(WV_ES2_PATCH_RC),0)
$(warning WebView ES2-fallback patch FAILED (rc=$(WV_ES2_PATCH_RC)) - image will ship unpatched WebView!)
endif

# Inherit from smdk3470-common
$(call inherit-product, device/samsung/smdk3470-common/smdk3470-common.mk)

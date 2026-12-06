#!/bin/bash
# build-android-images.sh [JOBS]: build the Android partitions that live in `super`
# (system, system_ext, product, vendor, vendor_dlkm, odm_dlkm), from the same
# hybris-23.2 tree as the HAL. libhybris loads Android's libraries and HALs from
# these at runtime, so they must match the droid-hal build. Same RAM needs as build-hal.sh.
P=$(cd "$(dirname "$0")/.." && pwd)
cd "$P/src" || exit 1
export PATH=$HOME/bin:$PATH
source "$P/scripts/hadk.env"
source build/envsetup.sh
breakfast P26 || exit 1
make -j"${1:-16}" systemimage systemextimage productimage vendorimage vendor_dlkmimage odm_dlkmimage

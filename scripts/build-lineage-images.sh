#!/bin/bash
# build-lineage-images.sh [JOBS]: build plain LineageOS 23.2 images for the
# P26's super partition (system, system_ext, product, vendor, vendor_dlkm,
# odm_dlkm) from this same tree, into out-lineage/.
#
# Why: Sailfish ships its own hybris-patched bionic/init/servicemanager under
# /usr/libexec/droid-hybris/system; the rest of /system and all of /vendor come
# from a normal LineageOS of the same Android version (23.2). Only lineage-24.0
# exists officially for the P26, so we build 23.2 ourselves. The hybris-patched
# tree can't build it (the bionic TLS patch removes ART's slot), so this script
# temporarily checks out the unpatched revision (m/hybris-23.2) of every project
# hybris-patches touches, builds, and puts the patched commits back.
#
# build/soong stays patched: its one patch only lets hybris/ keep Android.mk
# files, and our hybris/ projects need that to parse.
#
# Kernel: same source + config as out/ (no module signing, MODVERSIONS only), so
# the vendor_dlkm modules from here load on the kernel in hybris-boot.img.
set -e
P=$(cd "$(dirname "$0")/.." && pwd)
S=$P/src
STATE=$P/logs/hybris-patched-heads.txt
cd "$S"

PROJECTS=$(cd hybris-patches && find . -name '*.patch' -printf '%h\n' | sed 's|^\./||' | sort -u | grep -v '^build/soong$')

restore() {
    [ -f "$STATE" ] || return 0
    echo "restoring hybris-patched heads"
    while read -r proj sha; do git -C "$S/$proj" checkout -q "$sha"; done < "$STATE"
    rm -f "$STATE"
}
trap restore EXIT

if [ -f "$STATE" ]; then
    echo "$STATE exists: a previous run didn't restore. Restoring first."
    restore
fi
mkdir -p "$P/logs"
: > "$STATE"
for proj in $PROJECTS; do
    echo "$proj $(git -C "$proj" rev-parse HEAD)" >> "$STATE"
done
for proj in $PROJECTS; do
    n=$(git -C "$proj" rev-list --count m/hybris-23.2..HEAD)
    echo "unpatching $proj ($n hybris commits)"
    git -C "$proj" checkout -q m/hybris-23.2
done

export PATH=$HOME/bin:$PATH
export OUT_DIR=out-lineage   # must be relative: soong rejects an absolute OUT_DIR
set +e   # envsetup.sh doesn't survive set -e
source build/envsetup.sh
breakfast P26 || exit 1
make -j"${1:-16}" systemimage systemextimage productimage vendorimage vendor_dlkmimage odm_dlkmimage

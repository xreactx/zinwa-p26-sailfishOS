#!/bin/bash
# Apply zinwa-sailfish's local changes to the synced Android tree (idempotent). Run after every repo sync
# and after hybris-patches/apply-patches.sh --mb.
set -e
P=$(cd "$(dirname "$0")/.." && pwd); S=$P/src

# 1. Sailfish kernel config fragment, appended last to the P26 kernel config list.
cp $P/kernel/sailfish.config $S/kernel/xelex/mt6789/arch/arm64/configs/sailfish.config
grep -q 'sailfish.config' $S/device/xelex/P26/BoardConfig.mk || \
	printf '\n# Sailfish OS (zinwa-sailfish)\nTARGET_KERNEL_CONFIG += sailfish.config\n' >> $S/device/xelex/P26/BoardConfig.mk

# 2. hybris-boot mount-point fixup for P26, generated from device/p26-by-name.txt
#    (`adb shell ls -la /dev/block/by-name/` on a real P26, 2026-12-05). Replaces any older P26 entry.
F=$S/hybris/hybris-boot/fixup-mountpoints; T=$(mktemp)
sed -i '/^    "P26")$/,/^        ;;$/d' $F
{ echo '    "P26")'
  echo '        sed -i \'
  while read -r name node; do echo "            -e 's block/by-name/$name $node ' \\"; done < $P/device/p26-by-name.txt
  echo '            "$@"'
  echo '        ;;'; } > $T
sed -i '/^case "\$DEVICE" in$/r '"$T" $F
rm -f $T

# 2b. libhybris (in hybris/: Android 16 rejects Android.mk under external/): build only compat/ui (libui_compat_layer). A top-level Android.mk stops the build from
#     reading the other compat dirs (camera/media/surface_flinger), which target older Android APIs.
#     hybris-boot's hybris-hal needs libui_compat_layer (compat/ui) and libhwc2_compat_layer (compat/hwc2).
[ -d $S/hybris/libhybris/compat/ui ] && printf '%s\n' '# zinwa-sailfish: only the compat layers hybris-hal needs (see scripts/apply-local.sh)' \
	'ZINWA_LIBHYBRIS := $(call my-dir)' \
	'include $(ZINWA_LIBHYBRIS)/compat/ui/Android.mk' 'include $(ZINWA_LIBHYBRIS)/compat/hwc2/Android.mk' > $S/hybris/libhybris/Android.mk

# 2c. hybris/mw holds the middleware sources build_packages.sh --mw clones (incl. a 2nd libhybris).
# An empty Android.mk stops the Android build from descending into it (duplicate libhwc2_compat_layer).
mkdir -p $S/hybris/mw && echo "# zinwa-sailfish: keep the Android build out of hybris/mw (see scripts/apply-local.sh)" > $S/hybris/mw/Android.mk
# 3. Per-project patches: patches/<project path>/*.patch, applied with git am-style 3-way apply, skipped if present.
for d in $(cd $P/patches && find . -name '*.patch' -printf '%h\n' | sort -u); do
	for f in $P/patches/$d/*.patch; do
		if git -C $S/$d apply --reverse --check "$f" 2>/dev/null; then echo "already applied: $d/$(basename $f)"
		else git -C $S/$d apply --3way "$f" && echo "applied: $d/$(basename $f)"; fi
	done
done
echo "local changes applied"

#!/bin/bash
# Apply zinwa-sailfish's local changes to the synced Android tree (idempotent). Run after every repo sync
# and after hybris-patches/apply-patches.sh --mb.
set -e
P=$HOME/zinwa-sailfish; S=$P/src

# 1. Sailfish kernel config fragment, appended last to the P26 kernel config list.
cp $P/kernel/sailfish.config $S/kernel/xelex/mt6789/arch/arm64/configs/sailfish.config
grep -q 'sailfish.config' $S/device/xelex/P26/BoardConfig.mk || \
	printf '\n# Sailfish OS (zinwa-sailfish)\nTARGET_KERNEL_CONFIG += sailfish.config\n' >> $S/device/xelex/P26/BoardConfig.mk

# 2. hybris-boot mount-point fixup for P26.
#    PROVISIONAL: sdcPLACEHOLDER is not a real node. Replace with the real by-name -> sdXN map from
#    `adb shell ls -l /dev/block/by-name/` on a P26 before flashing anything.
F=$S/hybris/hybris-boot/fixup-mountpoints
grep -q '"P26")' $F || sed -i '/^case "\$DEVICE" in$/a\
    "P26")\
        # PROVISIONAL (zinwa-sailfish): real numbers needed from a device before flashing.\
        sed -i \\\
            -e '"'"'s block/by-name/userdata sdcPLACEHOLDER '"'"' \\\
            "$@"\
        ;;' $F
# 3. Per-project patches: patches/<project path>/*.patch, applied with git am-style 3-way apply, skipped if present.
for d in $(cd $P/patches && find . -name '*.patch' -printf '%h\n' | sort -u); do
	for f in $P/patches/$d/*.patch; do
		if git -C $S/$d apply --reverse --check "$f" 2>/dev/null; then echo "already applied: $d/$(basename $f)"
		else git -C $S/$d apply --3way "$f" && echo "applied: $d/$(basename $f)"; fi
	done
done
echo "local changes applied"

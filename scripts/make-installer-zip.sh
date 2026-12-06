#!/bin/bash
# Build a Sailfish OS installer zip for the Zinwa P26, to install with
# LineageOS recovery ("Apply update" -> "Apply from ADB", then `adb sideload`).
#
# The generic hybris installer doesn't fit the P26:
#  - it writes to /dev/block/by-name/boot, which doesn't exist (A/B: boot_a/boot_b);
#  - it mounts userdata as ext4, but on the P26 it is f2fs;
#  - it relies on the recovery's tar understanding bzip2.
# This zip uses the static busybox from hybris-boot for mount/tar and flashes
# hybris-boot.img to the active slot only, so the other slot stays as it was.
#
# Userdata must be freshly formatted in recovery first ("Factory reset" ->
# "Format data"). Stock Android/Lineage userdata is metadata-encrypted and
# hybris-boot can't read it.
#
# Usage: scripts/make-installer-zip.sh [OUTPUT.zip]
set -euo pipefail
P=$(cd "$(dirname "$0")/.." && pwd)
S=$P/src
O=$S/out/target/product/P26
IMG_DIR=$S/SailfishOScommunity-release-5.1.0.11-P26-zinwa
TARBALL=$(ls "$IMG_DIR"/sfe-P26-*.tar.bz2 | head -1)
OUT=${1:-$S/$(basename "$TARBALL" .tar.bz2)-installer.zip}

W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT
mkdir -p "$W/META-INF/com/google/android"

# update-binary (edify interpreter) and hybris-boot.img from the image itself,
# so the zip always matches the rootfs.
tar -xjf "$TARBALL" -C "$W" ./boot/update-binary ./boot/hybris-boot.img
mv "$W/boot/update-binary" "$W/META-INF/com/google/android/update-binary"
mv "$W/boot/hybris-boot.img" "$W/hybris-boot.img"
rmdir "$W/boot"
cp "$O/obj/ROOT/hybris-boot_intermediates/initramfs/bin/busybox" "$W/busybox"
ln "$TARBALL" "$W/rootfs.tar.bz2" 2>/dev/null || cp "$TARBALL" "$W/rootfs.tar.bz2"

cat > "$W/META-INF/com/google/android/updater-script" <<'EOF'
ui_print("");
ui_print("Sailfish OS installer for the Zinwa P26");
ui_print("");
assert(getprop("ro.product.device") == "P26" || getprop("ro.build.product") == "P26");
package_extract_file("busybox", "/tmp/sfos-busybox");
package_extract_file("install.sh", "/tmp/sfos-install.sh");
set_metadata("/tmp/sfos-busybox", "uid", 0, "gid", 0, "mode", 0755);
set_metadata("/tmp/sfos-install.sh", "uid", 0, "gid", 0, "mode", 0755);
ui_print("Mounting userdata ...");
run_program("/tmp/sfos-busybox", "sh", "/tmp/sfos-install.sh", "mount") == "0" || abort("Could not mount userdata as f2fs. Format data in recovery first.");
ui_print("Copying the rootfs archive (538 MB) ...");
package_extract_file("rootfs.tar.bz2", "/tmp/sfos-data/sailfishos-rootfs.tar.bz2");
ui_print("Extracting the rootfs (takes a few minutes) ...");
run_program("/tmp/sfos-busybox", "sh", "/tmp/sfos-install.sh", "extract") == "0" || abort("Failed to extract the rootfs!");
ui_print("Flashing hybris-boot.img to the active boot slot ...");
package_extract_file("hybris-boot.img", "/tmp/sfos-data/hybris-boot.img");
run_program("/tmp/sfos-busybox", "sh", "/tmp/sfos-install.sh", "flash") == "0" || abort("Failed to flash hybris-boot.img!");
run_program("/tmp/sfos-busybox", "sh", "/tmp/sfos-install.sh", "umount");
ui_print("Done. Reboot to system to start Sailfish OS.");
EOF

cat > "$W/install.sh" <<'EOF'
#!/tmp/sfos-busybox sh
# run as: /tmp/sfos-busybox sh /tmp/sfos-install.sh STEP
BB=/tmp/sfos-busybox
D=/tmp/sfos-data
DST=$D/.stowaways/sailfishos
case "$1" in
mount)
    $BB mkdir -p $D
    $BB umount /data 2>/dev/null
    $BB mount -t f2fs /dev/block/by-name/userdata $D || exit 1
    ;;
extract)
    $BB rm -rf $DST && $BB mkdir -p $DST || exit 1
    NO=--numeric-owner
    $BB tar --help 2>&1 | $BB grep -q numeric-owner || NO=
    ( $BB bunzip2 -c $D/sailfishos-rootfs.tar.bz2 || echo fail > /tmp/sfos-bz ) | $BB tar $NO -x -C $DST
    R=$?
    [ -e /tmp/sfos-bz ] && R=1
    $BB rm -f $D/sailfishos-rootfs.tar.bz2
    exit $R
    ;;
flash)
    SLOT=$(getprop ro.boot.slot_suffix 2>/dev/null)
    [ -n "$SLOT" ] || SLOT=$($BB cat /proc/cmdline /proc/bootconfig 2>/dev/null | $BB sed -n 's/.*androidboot.slot_suffix *= *"\{0,1\}\(_[ab]\).*/\1/p' | $BB head -1)
    [ -n "$SLOT" ] || exit 1
    $BB dd if=$D/hybris-boot.img of=/dev/block/by-name/boot$SLOT bs=4M conv=fsync || exit 1
    $BB rm -f $D/hybris-boot.img
    echo "flashed boot$SLOT"
    ;;
umount)
    $BB sync
    $BB umount $D
    ;;
esac
EOF

rm -f "$OUT"
# -0: the rootfs is already compressed; store everything.
python3 - "$W" "$OUT" <<'EOF'
import os, sys, zipfile
src, out = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(out, "w", zipfile.ZIP_STORED, allowZip64=True) as z:
    for root, _, files in os.walk(src):
        for f in sorted(files):
            p = os.path.join(root, f)
            z.write(p, os.path.relpath(p, src))
EOF
ls -la "$OUT"

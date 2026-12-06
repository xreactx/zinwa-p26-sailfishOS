# Installing Sailfish OS on the Zinwa P26 (draft, not yet tested)

Nothing here has been run on a phone yet. Each stage writes more than the one
before; stop at the first one that fails and debug from there.

The P26 is A/B with GKI boot (header v4): `boot` holds the kernel and a
generic ramdisk, `vendor_boot` holds the vendor ramdisk with the kernel
modules (including the UFS storage and USB drivers) and LineageOS recovery.
`init_boot` is not used by LineageOS and is left alone. Android's system and
vendor files live in logical partitions inside `super`.

Sailfish needs:
- our kernel (`boot`, `vendor_boot`, `dtbo` from this tree: the modules in
  `vendor_boot` must match the kernel);
- verification disabled (`vbmeta`);
- plain LineageOS 23.2 (same Android version as the hybris-23.2 base) in the
  `super` partitions (`scripts/build-lineage-images.sh`, output in
  `src/out-lineage/target/product/P26/`). Sailfish brings its own
  hybris-patched bionic/init/servicemanager under
  `/usr/libexec/droid-hybris/system`; everything else in /system and all of
  /vendor (HALs) comes from these partitions;
- the Sailfish rootfs in `userdata` at `/.stowaways/sailfishos` and
  `hybris-boot.img` in `boot`.

## 0. Before anything is written

- Bootloader unlocked (done).
- Host tools: `sudo apt install adb fastboot`.
- Get a copy of Zinwa's stock firmware if one exists: these steps replace the
  stock kernel and system on the active slot, so stock Android won't boot
  afterwards without it.
- Images (in `src/out/target/product/P26/` unless noted): `boot.img`,
  `vendor_boot.img`, `dtbo.img`, `hybris-boot.img`; the six super images from
  `src/out-lineage/target/product/P26/` (`system.img`, `system_ext.img`, `product.img`, `vendor.img`,
  `vendor_dlkm.img`, `odm_dlkm.img`), `flash/vbmeta-disabled.img` (made with
  `avbtool make_vbmeta_image --flags 3`), and the installer zip from
  `scripts/make-installer-zip.sh`.

## 1. Our kernel + LineageOS recovery (writes boot, vendor_boot, dtbo, vbmeta)

Phone in fastboot (power off, hold Volume Up + Power, choose fastboot):

```
fastboot flash vbmeta flash/vbmeta-disabled.img
fastboot flash dtbo dtbo.img
fastboot flash vendor_boot vendor_boot.img
fastboot flash boot boot.img
```

(These write the active slot only.) Then boot recovery: power off, Volume Up +
Power, choose recovery. If recovery comes up, the kernel and module set work.

## 2. Test hybris-boot without installing it (writes nothing)

From fastboot:

```
fastboot boot hybris-boot.img
```

With no rootfs installed yet, hybris-boot stops in its debug mode: a USB
network interface appears on the host and `telnet 192.168.2.15` gives a shell.
Check `dmesg`, `ls /dev/sdc*` (storage driver loaded) and
`cat /proc/cmdline`.

## 3. Android partitions in super (writes super)

From recovery: Advanced -> Enter fastboot (this is fastbootd, which can resize
logical partitions). Then:

```
for p in system system_ext product vendor vendor_dlkm odm_dlkm; do fastboot flash $p $p.img; done
```

## 4. Sailfish rootfs + hybris-boot (formats userdata, writes boot)

In recovery: Factory reset -> Format data (makes userdata a plain, unencrypted
f2fs; hybris-boot can't read the encrypted one). Then Apply update -> Apply
from ADB, and on the host:

```
adb sideload sfe-P26-5.1.0.11-zinwa-installer.zip
```

Accept the signature warning. The zip extracts the rootfs to
`/data/.stowaways/sailfishos` and writes `hybris-boot.img` to the active
`boot` slot. Reboot to system.

If Sailfish doesn't come up, hybris-boot falls back to the same telnet debug
shell as in step 2.

## Getting back to recovery

Recovery lives in `vendor_boot`, but on this boot layout it still runs with the
ramdisk from `boot`, so once `hybris-boot.img` is in `boot`, recovery no longer
starts. To use recovery again, from fastboot: `fastboot flash boot boot.img`
(the LineageOS one from this tree). The bootloader's fastboot mode is always
reachable (Volume Up + Power).

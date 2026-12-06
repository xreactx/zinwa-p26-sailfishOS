# Zinwa Sailfish

A Sailfish OS port to the **Zinwa P26**: a BlackBerry Passport with a new mainboard, built by Zinwa Technologies.

## Target hardware (from Zinwa's published specs)

| Part        | Detail                                              |
|-------------|-----------------------------------------------------|
| SoC         | MediaTek Helio G99 (MT6789)                         |
| RAM         | 12 GB LPDDR4X                                       |
| Storage     | 256 GB UFS 2.1 (no microSD)                         |
| Display     | 4.5" 1440x1440 (original Passport panel)            |
| Keyboard    | Original Passport touch-sensitive physical keyboard |
| Radio       | 4G LTE, VoLTE, dual SIM                             |
| Cameras     | 50 MP rear, 8 MP front                              |
| Battery     | 3900 mAh, 33 W USB-C charging                       |
| Stock OS    | Android 14                                          |

## Approach

Standard Sailfish hardware-adaptation (HADK, https://hadk.sailfishos.org/):
libhybris + droid-hal, built on the **official LineageOS support** for this device
rather than on stock firmware.

## Upstream sources (LineageOS, codename `P26`, vendor_short `xelex`)

| Repo | Branches |
|------|----------|
| LineageOS/android_kernel_xelex_mt6789 (Linux 5.10, shared with Q25) | lineage-23.2, lineage-24.0 (only 2 commits apart) |
| LineageOS/android_device_xelex_P26 | lineage-24.0 |
| LineageOS/android_device_xelex_mt6789-common | lineage-24.0 |
| LineageOS/android_device_xelex_Q25 (sister device, reference) | lineage-23.2, lineage-24.0 |
| TheMuppets/proprietary_vendor_xelex_P26, _mt6789-common | lineage-24.0 |

Device facts from lineage_wiki `_data/devices/P26.yml`: A/B device, `fastboot flashing unlock`,
install method fastboot_nexus, recovery lives in `vendor_boot`, flash boot/dtbo/vbmeta before recovery.
Boot menu: power off, hold Volume Up + Power.

Note: that YAML lists a 720x720 3.5" LCD, 3000 mAh, LPDDR5 and microSD, which conflicts with Zinwa's
spec sheet (1440x1440 4.5", 3900 mAh, LPDDR4X, no microSD). It looks copied from the Q25 entry;
confirm against the device tree / hardware.

## Plan

- Android base: **hybris-23.2** (newest mer-hybris base; there is no hybris-24.0).
- P26 + mt6789-common trees exist only on lineage-24.0, so they need backporting to 23.2,
  using the Q25 lineage-23.2 tree as the reference. Kernel already has a 23.2 branch.
- Kernel: run mer_verify_kernel_config against the mt6789 defconfig and add the Sailfish-required options.

## Status

Project started 2026-12-05. First image built 2026-12-06 on hyve-core
(`sfe-P26-5.1.0.11-zinwa.tar.bz2`, 538 MB, 769 packages). Not yet flashed.

## Kernel config

The P26 kernel is a GKI-style 5.10 build (`gki_defconfig mgk.config entry_level.config q30_v1_factory.config`,
boot header v4, vendor_boot, modules built from source and listed in `device/xelex/P26/kernel/modules.load*`).
Stock GKI lacks many options Sailfish needs (DEVTMPFS, SYSVIPC, FHANDLE, PID_NS, CGROUP_DEVICE...).
`kernel/sailfish.config` adds them; it goes last in `TARGET_KERNEL_CONFIG`.
mer_verify_kernel_config: 23 errors / 54 warnings before, **0 errors** after (remaining warnings are NFS/CIFS/etc.
deliberately skipped). Checked with a host-gcc olddefconfig; re-verify against the real clang build's .config.

## Getting the source

```
mkdir -p src && cd src
repo init -u https://github.com/mer-hybris/android.git -b hybris-23.2 --depth=1 --no-clone-bundle
mkdir -p .repo/local_manifests && cp ../manifests/P26.xml .repo/local_manifests/
repo sync -c -j8 --no-tags --no-clone-bundle --optimized-fetch --force-sync
```

Needs `git-lfs` installed first (`git lfs install`), or the chromium-webview prebuilts fail to check out.
Then fetch every LFS file (the P26 radio images in vendor/xelex/P26 are LFS; without this the build fails with
`dpm.img SHA1 mismatch`):

```
repo forall -j8 -c 'if [ -n "$(git lfs ls-files | head -1)" ]; then git lfs install --local; git lfs pull; fi'
```

(external/rust/android-crates-io fails to pull: googlesource does not serve LFS. It's one test tarball and can be ignored.)
About 110 GB. Then `hybris-patches/apply-patches.sh --mb` and `scripts/apply-local.sh`.

## Packaging repos

Cloned into the synced tree (not in the manifest):

```
git clone --recurse-submodules https://github.com/xreactx/droid-hal-xelex-P26 src/rpm
git clone --recurse-submodules https://github.com/xreactx/droid-config-P26 src/hybris/droid-configs
git clone https://github.com/xreactx/droid-hal-version-P26 src/hybris/droid-hal-version-P26
```

`scripts/apply-local.sh` patches `rpm/dhd` (C++17 for simg2img/img2simg), so clone these before running it.

## Local changes and build

- `scripts/apply-local.sh` applies our changes to the synced tree (kernel fragment into the P26 kernel config;
  P26 entry in hybris-boot `fixup-mountpoints`). Run after `repo sync` and `hybris-patches/apply-patches.sh --mb`.
- The P26 `fixup-mountpoints` entry is generated from `device/p26-by-name.txt`, the real partition map from
  `adb shell ls -la /dev/block/by-name/` on a P26 (2026-12-05): all partitions are on UFS LUN `sdc`, e.g.
  `userdata` -> `sdc60`, `super` -> `sdc59`, `boot_a` -> `sdc28`.
- On a machine with enough RAM (>= 32 GB): `scripts/build-hal.sh [JOBS]` (default 16).
- On the overheating PC, heavy jobs run via `scripts/run-guarded.sh NAME CORE CMD` (one core only) (thermal guard `scripts/guard.sh`, pause 85 C /
  resume 75 C, requires the 3.5 GHz CPU cap).

#!/bin/bash
# One-time root setup: unpack the Sailfish Platform SDK and the HADK Ubuntu build chroot
# into /srv/sailfishos. Run as: sudo bash scripts/setup-sdk.sh
# Thermal-safe for this PC: caps CPUs at 3.5 GHz, extracts on core 0 under the guard (85/75 C).
set -e
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
DL=/home/xreactx/zinwa-sailfish/sdk-dl
LOG=/home/xreactx/zinwa-sailfish/logs
GUARD=/home/xreactx/hakios-6t-port/logs/guard/guard.sh
ROOT=/srv/sailfishos

for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_max_freq; do echo 3500000 > $f; done

extract() {  # extract TARBALL DEST
	mkdir -p "$2"
	if [ -e "$2/etc/os-release" ]; then echo "$2 already populated, skipping"; return; fi
	echo "extracting $(basename $1) -> $2"
	taskset -c 0 tar --numeric-owner -p -xjf "$1" -C "$2" &
	echo $! > $LOG/extract.pid
	bash $GUARD $LOG/extract.pid $LOG/extract.guard 85 75   # returns when tar exits
}
extract $DL/Jolla-latest-SailfishOS_Platform_SDK_Chroot-i486.tar.bz2 $ROOT/sdks/sfossdk
extract $DL/ubuntu-focal-20210531-android-rootfs.tar.bz2 $ROOT/sdks/ubuntu
chown xreactx:xreactx $LOG/extract.*
grep PRETTY_NAME $ROOT/sdks/sfossdk/etc/os-release $ROOT/sdks/ubuntu/etc/os-release
echo "done"

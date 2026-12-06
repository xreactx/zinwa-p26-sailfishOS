#!/bin/bash
# One-time root setup: unpack the Sailfish Platform SDK (and, if downloaded, the HADK Ubuntu chroot)
# into /srv/sailfishos, and install the sudoers rule that lets the build user enter the SDK chroot.
# Run as: sudo bash scripts/setup-sdk.sh [--thermal]
#   --thermal: for the overheating PC only: caps CPUs at 3.5 GHz and extracts on core 0 under the guard (85/75 C).
# The Ubuntu chroot is optional: the Android side builds fine directly on an Ubuntu host (see build-hal.sh).
set -e
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
P=$(cd "$(dirname "$0")/.." && pwd)
DL=$P/sdk-dl
LOG=$P/logs
GUARD=$P/scripts/guard.sh
ROOT=/srv/sailfishos
OWNER=$(stat -c %U "$P")
THERMAL=0; [ "$1" = --thermal ] && THERMAL=1
mkdir -p $LOG

[ $THERMAL = 1 ] && for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_max_freq; do echo 3500000 > $f; done

extract() {  # extract TARBALL DEST
	mkdir -p "$2"
	if [ -e "$2/etc/os-release" ]; then echo "$2 already populated, skipping"; return; fi
	echo "extracting $(basename $1) -> $2"
	if [ $THERMAL = 1 ]; then
		taskset -c 0 tar --numeric-owner -p -xjf "$1" -C "$2" &
		echo $! > $LOG/extract.pid
		bash $GUARD $LOG/extract.pid $LOG/extract.guard 85 75   # returns when tar exits
		chown $OWNER: $LOG/extract.*
	else
		tar --numeric-owner -p -xjf "$1" -C "$2"
	fi
}
extract $DL/Jolla-latest-SailfishOS_Platform_SDK_Chroot-i486.tar.bz2 $ROOT/sdks/sfossdk
U=$DL/ubuntu-focal-20210531-android-rootfs.tar.bz2
[ -e $U ] && extract $U $ROOT/sdks/ubuntu
mkdir -p $ROOT/targets $ROOT/toolings

# Passwordless entry to the SDK chroot for the repo owner (only sdk-chroot itself).
S=$(mktemp)
sed "s/^xreactx /$OWNER /" $P/scripts/sudoers-sfossdk > $S
visudo -cf $S && install -m 0440 -o root -g root $S /etc/sudoers.d/sfossdk
rm -f $S

grep -h PRETTY_NAME $ROOT/sdks/*/etc/os-release
echo "done"

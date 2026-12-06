#!/bin/bash
# build-hal.sh [JOBS]: breakfast P26 and build hybris-hal + droidmedia.
# Needs >= ~32 GB RAM (Soong analysis alone takes ~25 GB). Default 16 jobs; each adds ~1-2 GB.
# Not for the overheating PC: use run-guarded.sh with one core there.
P=$(cd "$(dirname "$0")/.." && pwd)
cd "$P/src" || exit 1
export PATH=$HOME/bin:$PATH
# PORT_ARCH etc.: droidmedia's target list depends on PORT_ARCH (without it, it silently picks 32-bit targets)
source "$P/scripts/hadk.env"
source build/envsetup.sh
breakfast P26 || exit 1
make -j"${1:-16}" hybris-hal droidmedia

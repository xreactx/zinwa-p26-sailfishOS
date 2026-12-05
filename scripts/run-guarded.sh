#!/bin/bash
# run-guarded.sh NAME CORES CMD...  - run CMD detached on one core (CORES must be a single CPU, e.g. 0) under the thermal guard.
# Writes logs/NAME.{log,pid,guard}. Aborts the job if the guard is not alive after launch.
set -e
name=$1 cores=$2; shift 2
P=$(cd "$(dirname "$0")/.." && pwd); L=$P/logs; G=$P/scripts/guard.sh
case $cores in *[!0-9]*|'') echo "one core only (got '$cores'): the machine froze on 2 cores"; exit 1;; esac
mkdir -p $L; rm -f $L/$name.pid
max=$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_max_freq)
[ "$max" -le 3500000 ] || { echo "CPU cap is $max, expected <= 3500000 (run setup-sdk.sh or set it)"; exit 1; }
nohup setsid bash $G $L/$name.pid $L/$name.guard 85 75 >/dev/null 2>&1 </dev/null &
gpid=$!
nohup setsid bash -c 'echo $$ > "$0"; exec taskset -c "$1" bash -c "$2"' $L/$name.pid "$cores" "$*" > $L/$name.log 2>&1 </dev/null &
sleep 2
if kill -0 $gpid 2>/dev/null; then echo "started $name: pid $(cat $L/$name.pid), guard $gpid"
else echo "guard died; killing job"; kill -TERM -- -$(cat $L/$name.pid) 2>/dev/null; exit 1; fi

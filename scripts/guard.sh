#!/bin/bash
# guard.sh PIDFILE LOG [PAUSE RESUME]: SIGSTOP the job's process tree at >= PAUSE C (CPU package), SIGCONT at <= RESUME C; every 0.2 s.
# Copied from the HakiOS port's guard (original folder removed). Sensor: coretemp hwmon temp1 (Package id 0).
pidfile=$1 log=$2 hi=${3:-85} lo=${4:-75}
h=$(dirname "$(grep -l '^coretemp$' /sys/class/hwmon/*/name)")
tree() { local p=$1; echo $p; for c in $(pgrep -P $p); do tree $c; done; }
while [ ! -s "$pidfile" ]; do sleep 0.2; done
root=$(cat "$pidfile") stopped=0 max=0
echo "$(date +%T) guarding $root (pause $hi C, resume $lo C)" >> "$log"
while kill -0 $root 2>/dev/null; do
	t=$(( $(cat $h/temp1_input) / 1000 ))
	[ $t -gt $max ] && max=$t
	if [ $stopped = 0 ] && [ $t -ge $hi ]; then
		kill -STOP $(tree $root) 2>/dev/null; stopped=1; echo "$(date +%T) pause at $t C" >> "$log"
	elif [ $stopped = 1 ] && [ $t -le $lo ]; then
		kill -CONT $(tree $root) 2>/dev/null; stopped=0; echo "$(date +%T) resume at $t C" >> "$log"
	fi
	sleep 0.2
done
echo "$(date +%T) job ended; max $max C" >> "$log"

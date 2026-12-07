#!/bin/sh
# Usage: sample.sh PID OUT
# Writes "epoch_seconds rss_kib cpu_time" for PID every 200 ms until PID exits.
# cpu_time is the ps TIME field (user + system), such as 0:01.23.
set -u
pid=$1
out=$2
: > "$out"
while line=$(ps -o rss=,time= -p "$pid"); do
	now=$(perl -MTime::HiRes=time -e 'printf "%.3f", time')
	echo "$now $line" >> "$out"
	sleep 0.2
done

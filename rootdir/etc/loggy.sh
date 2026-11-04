#!/bin/sh
# loggy.sh — opt-in persistent logging (persist.debug.loggy=1)
# /cache is only ~295MB: cap file sizes and drop logs from previous boots.

rm -f /cache/logcat_*.txt /cache/radio_*.txt /cache/kmsg_*.txt \
      /cache/last_kmsg*.txt /cache/tombstones_*

date=`date +%F_%H-%M-%S`
logcat -b all -v time -r 8192 -n 2 -f /cache/logcat_${date}.txt &
logcat -b radio -v time -r 4096 -n 1 -f /cache/radio_${date}.txt &
cat /dev/kmsg | head -c 16777216 > /cache/kmsg_${date}.txt &
cp -r /data/tombstones /cache/tombstones_${date} &
cat /proc/last_kmsg > /cache/last_kmsg${date}.txt

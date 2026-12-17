#!/bin/sh
# loggy.sh — opt-in persistent logging (persist.debug.loggy=1)
#
# rework 2026-12-16, after /cache filled to 100% and logging silently
# died mid-session (freeze evidence lost). failure analysis:
#  - per-boot tombstone copies duplicated the SAME ~7MB every boot, and
#    'rm -f' without -r never deleted the directories -> ~140MB garbage
#    over 11 days, the main cause of the overflow
#  - worst-case volume per boot (~50MB: logcat 24 + radio 8 + kmsg 16)
#    x several boots/day x 2-day retention never fit 295MB
#  - /dev/kmsg capture always wrote 0 bytes: kernel 3.4 has no /dev/kmsg
#    (introduced in 3.5). kernel lines already arrive via logd in
#    'logcat -b all' (freeze-session logs were full of them) — the
#    separate capture was redundant and is dropped
#
# design goals:
#  1. NEVER fill /cache: hard budget enforced at every boot, oldest
#     files first. the running boot's capture cannot be hit (it does
#     not exist yet when this script runs)
#  2. the two most recent boot sessions always survive, even if older
#     than the time-based retention (freeze noticed days later)
#  3. time-based retention: everything else older than 2 days goes
#  4. small footprint: survivors are gzipped in parallel batches
#     (~8x smaller; gzip preserves mtime -> retention unaffected).
#     retention runs BEFORE gzip — no time wasted compressing files
#     that are about to be deleted
#  5. tombstones: deduplicated into ONE shared dir (no per-boot copies)

cd /cache || exit 0

SES_RE='[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]_[0-9][0-9]-[0-9][0-9]-[0-9][0-9]'

# --- step 1: merge legacy per-boot tombstone dirs into the shared dir,
# then dedupe-copy new tombstones (same filenames never re-copied) ---
mkdir -p /cache/tombstones
for d in tombstones_*/; do
  [ -d "$d" ] || continue
  for t in "$d"*; do
    b=$(basename "$t")
    [ -e "/cache/tombstones/$b" ] || cp "$t" /cache/tombstones/ 2>/dev/null
  done
  rm -rf "$d"
done
for t in /data/tombstones/*; do
  [ -f "$t" ] || continue
  b=$(basename "$t")
  [ -e "/cache/tombstones/$b" ] || cp "$t" /cache/tombstones/ 2>/dev/null
done

# --- step 2: determine the two most recent boot sessions ---
# session id = the timestamp embedded in file names; ordering by mtime.
# (the embedded timestamp depends on the boot-time clock and is not
# trustworthy itself, hence mtime ordering)
keep=$(ls -t logcat_*.txt* 2>/dev/null | while read f; do
  echo "$f" | grep -oE "$SES_RE" | head -1
done | uniq | head -2)

# --- step 3: time-based retention (2 days), last-2-sessions exempt ---
find . -maxdepth 1 \( -name 'logcat_*' -o -name 'radio_*' -o -name 'last_kmsg*' \) -mtime +2 2>/dev/null | while read f; do
  sid=$(echo "$f" | grep -oE "$SES_RE" | head -1)
  echo "$keep" | grep -qx "$sid" || rm -f "$f"
done
find /cache/tombstones -mtime +2 -delete 2>/dev/null

# --- step 4: gzip survivors of previous boots, 4 parallel batches ---
# their writers died with the reboot; gzip preserves mtime.
i=0
for f in logcat_*.txt logcat_*.txt.[0-9] radio_*.txt radio_*.txt.[0-9] last_kmsg*.txt; do
  [ -f "$f" ] || continue
  gzip -f "$f" 2>/dev/null &
  i=$((i + 1))
  [ $((i % 4)) -eq 0 ] && wait
done
wait

# --- step 5: hard budget 150MB — oldest first, last-2-sessions exempt ---
# runs after gzip so enforcement sees the final (compressed) sizes
budget=150000
total=$(du -sk logcat_* radio_* last_kmsg* tombstones 2>/dev/null | awk '{s+=$1} END {print s+0}')
if [ "$total" -gt "$budget" ]; then
  for f in $(ls -tr logcat_* radio_* last_kmsg* 2>/dev/null); do
    [ "$total" -le "$budget" ] && break
    sid=$(echo "$f" | grep -oE "$SES_RE" | head -1)
    echo "$keep" | grep -qx "$sid" && continue
    sz=$(du -sk "$f" 2>/dev/null | cut -f1)
    sz=${sz:-0}
    rm -f "$f" && total=$((total - sz))
  done
fi

# --- step 6: start this boot's captures ---
# rotation 4MB + 1 backup (max 8MB/boot uncompressed, ~1MB after gzip).
# kernel lines are inside '-b all' (logd reads /proc/kmsg on 3.4).
date=$(date +%F_%H-%M-%S)
logcat -b all -v time -r 4096 -n 1 -f /cache/logcat_${date}.txt &
logcat -b radio -v time -r 2048 -n 1 -f /cache/radio_${date}.txt &
cat /proc/last_kmsg > /cache/last_kmsg${date}.txt

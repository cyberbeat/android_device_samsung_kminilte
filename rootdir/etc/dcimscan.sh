#!/system/bin/sh
# Media scan trigger for /sdcard/DCIM.
#
# Works around apps that write media via file path without notifying
# MediaStore (e.g. Fossify Camera: on Android 10 file-path writes to
# DCIM still succeed, so its MediaStore-insert fallback never runs and
# it never calls MediaScannerConnection.scanFile -- files stay invisible
# to galleries until the next boot scan).
#
# inotifyd watches DCIM and all subdirs existing at service start and
# triggers a MediaScanner pass on each new/closed file. When a new subdir
# appears, its current contents are scanned once; the watcher stays dead
# until reboot (oneshot service, no init restart) — dirs created later
# aren't watched, an acceptable trade-off vs. init restart loops.

AM=/system/bin/am
DCIM=/sdcard/DCIM
SCAN_INTENT=android.intent.action.MEDIA_SCANNER_SCAN_FILE

# inotifyd callback mode: invoked as "dcimscan.sh EVENTS WATCHED [NAME]"
if [ $# -gt 0 ]; then
    target="$2"
    [ -n "$3" ] && target="$2/$3"
    if [ -d "$target" ]; then
        # new or moved-in subdir: scan its contents, then restart the
        # watcher (init restarts it) so the dir gets its own watch
        $AM broadcast -a $SCAN_INTENT -d "file://$target" >/dev/null 2>&1
        kill $PPID 2>/dev/null || pkill -f "inotifyd.*$0"
        exit 0
    fi
    if [ ! -e "$target" ]; then
        # 'd'/'y' (delete/moved out): scanning the vanished path does
        # nothing — MediaStore prunes stale rows only when the PARENT
        # directory is rescanned
        $AM broadcast -a $SCAN_INTENT -d "file://$2" >/dev/null 2>&1
        exit 0
    fi
    # 'n' (create) can fire mid-write; give the writer a moment
    sleep 1
    $AM broadcast -a $SCAN_INTENT -d "file://$target" >/dev/null 2>&1
    exit 0
fi

# daemon mode: watch DCIM + existing subdirs (inotifyd is non-recursive)
# DCIM may not exist yet (fresh data wipe / before the first photo is
# saved): just exit — the service is oneshot, so init won't restart us
# (restarting would crash-loop since inotifyd exits instantly with no
# watches). Media files appear in MediaStore via the app's own scan
# anyway; the watcher is only a fallback for path-written media.
[ -d "$DCIM" ] || exit 0
set --
for d in "$DCIM" "$DCIM"/*/; do
    [ -d "$d" ] && set -- "$@" "${d%/}:wmndy"
done
exec /system/bin/inotifyd "$0" "$@"

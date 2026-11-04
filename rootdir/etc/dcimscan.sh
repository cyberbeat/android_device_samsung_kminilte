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
# appears, the watcher kills itself; init restarts the non-oneshot
# service with a fresh watch list including the new dir.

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
    # 'n' (create) can fire mid-write; give the writer a moment
    sleep 1
    $AM broadcast -a $SCAN_INTENT -d "file://$target" >/dev/null 2>&1
    exit 0
fi

# daemon mode: watch DCIM + existing subdirs (inotifyd is non-recursive)
set --
for d in "$DCIM" "$DCIM"/*/; do
    [ -d "$d" ] && set -- "$@" "${d%/}:wmn"
done
exec /system/bin/inotifyd "$0" "$@"

#!/bin/sh
# Keep power ownership in a separate process so even a native crash is cleaned up.
cd /mnt/us/extensions/k3clock || exit 1
umask 077
lock=/tmp/k3clock-session
mkdir "$lock" || exit 1
owned=0
child=
finish() {
    rc=$?
    trap - EXIT
    trap '' HUP INT TERM
    if [ -n "$child" ]; then
        kill -TERM "$child" 2>/dev/null
        wait "$child" 2>/dev/null
    fi
    if [ "$owned" = 1 ]; then
        if ! lipc-set-prop com.lab126.powerd preventScreenSaver 0; then
            echo "Cannot restore screen saver; restart Kindle." >&2
            rc=1
        fi
    fi
    rmdir "$lock"
    exit "$rc"
}
trap finish EXIT
trap 'exit 1' HUP INT TERM
exec >clock.log 2>&1
if [ "$1" != "--probe" ]; then sleep 3; fi
./k3clock --probe || exit 1
if [ "$1" = "--system-sleep" ]; then
    echo "Using system sleep policy; clock may stop when device sleeps."
    prior=unchanged
else
    prior=$(lipc-get-prop -i com.lab126.powerd preventScreenSaver) || prior=unknown
    case "$prior" in
        0|1) ;;
        *) echo "Cannot read screen saver state. Use Start with system sleep."; exit 1 ;;
    esac
fi
echo "preventScreenSaver=$prior"
if [ "$1" = "--probe" ]; then echo "Preflight OK"; exit 0; fi
if [ "$prior" = 0 ]; then
    lipc-set-prop com.lab126.powerd preventScreenSaver 1 || exit 1
    owned=1
fi
K3CLOCK_POLICY=awake
if [ "$prior" = unchanged ]; then K3CLOCK_POLICY=system; fi
export K3CLOCK_POLICY
./k3clock --run &
child=$!
wait "$child"
rc=$?
child=
exit "$rc"

#!/bin/sh
# larp-autofit: Hyprland follows the size of the VMware window (resize, maximize, full screen).
#
# VMware sends each new window size to the guest (open-vm-tools resolutionKMS -> vmwgfx), and the
# kernel raises a drm "change" event. Hyprland's backend (aquamarine) re-probes the connector but
# keeps its old mode list for a connector that stays connected, so the desktop keeps its old size.
# This watcher reads the new preferred mode from sysfs and applies it as a custom mode.
#
# Scale: LARP_SCALE (default 2, like Windows at 200 %). Hyprland needs a whole logical size, so the
# mode is rounded down to a multiple of the scale's numerator (2 -> even sizes, 1.5 -> multiples
# of 3): at most a few pixels of border. Started by hyprland.lua.
conn=$(ls -d /sys/class/drm/card*-Virtual-1 2>/dev/null | head -n 1)
[ -n "$conn" ] || { echo "larp-autofit: no Virtual-1 connector (not VMware?)" >&2; exit 0; }
scale=${LARP_SCALE:-2}
step=$(awk -v s="$scale" 'function g(a,b){return b?g(b,a%b):a} BEGIN{n=int(s*120+0.5); print n/g(n,120)}')
last=""
current() { head -n 1 "$conn/modes" 2>/dev/null; }
apply() {
    m=$1
    [ -n "$m" ] && [ "$m" != "$last" ] || return 0
    w=$(( ${m%x*} / step * step )); h=$(( ${m#*x} / step * step ))
    hyprctl eval "hl.monitor({output=\"Virtual-1\",mode=\"${w}x${h}@60\",position=\"0x0\",scale=$scale})" >/dev/null && last=$m
}
apply "$(current)"
# Desktop ready: the LARP Full window (Windows, larp-full-window.ps1) reads this through VMware
# Tools and only then lifts its start screen.
sleep 0.5
vmware-rpctool "info-set guestinfo.larp.ready 1" >/dev/null 2>&1
# The new size reaches sysfs once aquamarine has re-probed, a few ms after the event: poll briefly
# (every 20 ms, at most 2 s) and apply as soon as it changes.
udevadm monitor --kernel --subsystem-match=drm | while read -r line; do
    case $line in
        *change*)
            i=0
            while [ $i -lt 100 ]; do
                m=$(current)
                if [ "$m" != "$last" ]; then apply "$m"; break; fi
                sleep 0.02; i=$((i + 1))
            done ;;
    esac
done

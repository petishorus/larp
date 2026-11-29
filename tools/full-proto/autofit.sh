#!/bin/sh
# larp-autofit: Hyprland follows the size of the VMware window (resize, maximize, full screen).
#
# VMware sends each new window size to the guest (open-vm-tools resolutionKMS -> vmwgfx), and the
# kernel raises a drm "change" event. Hyprland's backend (aquamarine) re-probes the connector but
# keeps its old mode list for a connector that stays connected, so the desktop keeps its old size.
# This watcher reads the new preferred mode from sysfs and applies it as a custom mode.
# Started by hyprland.lua. Scale: LARP_SCALE (default 1).
conn=$(ls -d /sys/class/drm/card*-Virtual-1 2>/dev/null | head -n 1)
[ -n "$conn" ] || { echo "larp-autofit: no Virtual-1 connector (not VMware?)" >&2; exit 0; }
last=""
apply() {
    m=$(head -n 1 "$conn/modes" 2>/dev/null)
    [ -n "$m" ] && [ "$m" != "$last" ] || return 0
    hyprctl eval "hl.monitor({output=\"Virtual-1\",mode=\"$m@60\",position=\"0x0\",scale=${LARP_SCALE:-1}})" >/dev/null && last=$m
}
apply
# The new size reaches sysfs once aquamarine has re-probed: check shortly after each event.
udevadm monitor --kernel --subsystem-match=drm | while read -r line; do
    case $line in *change*) sleep 0.4; apply; sleep 1; apply ;; esac
done

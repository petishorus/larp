#!/bin/sh
# larp-autofit: Hyprland follows the size of its window on Windows (resize, maximize, full screen).
#
# Two sources, the first one present wins:
# - the LARP Full window (larp-full-window.ps1) writes its exact view size to guestinfo.larp.size
#   (VMware Tools); polled here. Workstation's own autofit would follow its hidden window instead.
# - VMware Workstation's "Autofit guest" (plain Workstation window): open-vm-tools resolutionKMS
#   passes the size to vmwgfx and the kernel raises a drm "change" event. Hyprland's backend
#   (aquamarine) keeps its old mode list for a connector that stays connected, so the new
#   preferred mode is read from sysfs and applied here.
#
# Scale: LARP_SCALE (default 2, like Windows at 200 %). Hyprland needs a whole logical size, so the
# mode is rounded down to a multiple of the scale's numerator (2 -> even sizes, 1.5 -> multiples
# of 3): at most a few pixels of border. Started by the protected Hyprland base (linux/full/hyprland.lua); sets guestinfo.larp.ready once
# the desktop has its size (the LARP Full window lifts its start screen then) and
# guestinfo.larp.applied after each change (it lifts its resize snapshot then).
# A Hyprland restart starts new copies: stop the ones left from the previous session.
for p in $(pgrep -f larp-autofit); do [ "$p" != "$$" ] && kill "$p" 2>/dev/null; done
conn=$(ls -d /sys/class/drm/card*-Virtual-1 2>/dev/null | head -n 1)
[ -n "$conn" ] || { echo "larp-autofit: no Virtual-1 connector (not VMware?)" >&2; exit 0; }
scale=${LARP_SCALE:-2}
step=$(awk -v s="$scale" 'function g(a,b){return b?g(b,a%b):a} BEGIN{n=int(s*120+0.5); print n/g(n,120)}')
last=""
current() { head -n 1 "$conn/modes" 2>/dev/null; }
host_size() { vmware-rpctool "info-get guestinfo.larp.size" 2>/dev/null; }
apply() {
    m=$1
    case $m in [0-9]*x[0-9]*) ;; *) return 0 ;; esac
    [ "$m" != "$last" ] || return 0
    w=$(( ${m%x*} / step * step )); h=$(( ${m#*x} / step * step ))
    [ "$w" -ge 320 ] && [ "$h" -ge 200 ] || return 0
    rule="hl.monitor({output=\"Virtual-1\",mode=\"${w}x${h}@60\",position=\"0x0\",scale=$scale})"
    hyprctl eval "$rule" >/dev/null || return 0
    last=$m
    # The protected base loads it again on every config reload (rice apply / rice dev): the screen
    # keeps its size and scale instead of going back to the default mode.
    mkdir -p ~/.cache/wsl-desktop/full && printf '%s\n' "$rule" > ~/.cache/wsl-desktop/full/monitor.lua
    # Tell the LARP Full window which size is now on screen (it lifts its resize snapshot then).
    vmware-rpctool "info-set guestinfo.larp.applied $m" >/dev/null 2>&1
}

s=$(host_size)
case $s in *x*) apply "$s" ;; *) apply "$(current)" ;; esac
sleep 0.5
vmware-rpctool "info-set guestinfo.larp.ready 1" >/dev/null 2>&1

# Hyprland's current mode, e.g. 2880x1800 (from the line under "Monitor Virtual-1").
current_mode() { hyprctl monitors 2>/dev/null | awk '/^Monitor Virtual-1/{getline; split($1, a, "@"); print a[1]; exit}'; }
# What apply() would set for size $1 (rounded to the scale step).
target() { echo "$(( ${1%x*} / step * step ))x$(( ${1#*x} / step * step ))"; }

# LARP Full window: follow the size it writes (cheap poll, ~7 per second), and once a second check
# that Hyprland really has it: a VMware layout change (the guest reattached to a new Workstation
# window, resume) can reset the mode without the written size changing.
(
    n=0
    while :; do
        s=$(host_size)
        case $s in
            *x*)
                apply "$s"
                n=$((n + 1))
                if [ $n -ge 7 ]; then
                    n=0
                    if [ "$(current_mode)" != "$(target "$s")" ]; then last=""; apply "$s"; fi
                fi ;;
        esac
        sleep 0.15
    done
) &

# Plain Workstation window: follow VMware's autofit, unless the LARP Full window drives the size.
# The new size reaches sysfs once aquamarine has re-probed, a few ms after the event: poll briefly
# (every 20 ms, at most 2 s) and apply as soon as it changes.
udevadm monitor --kernel --subsystem-match=drm | while read -r line; do
    case $line in
        *change*)
            # Driven by the LARP Full window: VMware changed the layout under it, put its size back.
            s=$(host_size)
            case $s in *x*) sleep 0.3; last=""; apply "$s"; continue ;; esac
            i=0
            while [ $i -lt 100 ]; do
                m=$(current)
                if [ "$m" != "$last" ]; then apply "$m"; break; fi
                sleep 0.02; i=$((i + 1))
            done ;;
    esac
done

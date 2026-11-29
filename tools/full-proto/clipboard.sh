#!/bin/sh
# larp-clipboard: share the text clipboard between Hyprland and Windows (LARP Full window).
#
# VMware Tools only share the clipboard with X11 desktops, so LARP Full carries it itself through
# VMware Tools guest variables (no network, no shared folder):
#   - guest -> Windows: every change of the Wayland clipboard (wl-paste --watch) is stored, base64,
#     in guestinfo.larp.clip; the LARP Full window reads it when it loses focus (you are about to
#     paste in Windows) and puts it on the Windows clipboard.
#   - Windows -> guest: when the LARP Full window gets focus back, it writes the Windows clipboard
#     to guestinfo.larp.hostclip if it changed; this script polls it and copies it with wl-copy.
# Text only, up to 48 KB per copy. Started by the protected Hyprland base (linux/full/hyprland.lua).
#   larp-clipboard          run both directions
#   larp-clipboard --out    (internal) called by wl-paste --watch with the clipboard on stdin
MAX=49152

if [ "$1" = "--out" ]; then
    data=$(head -c $((MAX + 1)) | base64 -w 0)
    # Over the limit: keep the previous value rather than send a truncated text.
    [ ${#data} -le $((MAX * 4 / 3 + 4)) ] || exit 0
    vmware-rpctool "info-set guestinfo.larp.clip $data" >/dev/null 2>&1
    exit 0
fi

# A Hyprland restart starts new copies: stop the ones left from the previous session.
for p in $(pgrep -f larp-clipboard); do [ "$p" != "$$" ] && kill "$p" 2>/dev/null; done
pkill -f "wl-paste --type text --watch" 2>/dev/null
command -v vmware-rpctool >/dev/null && command -v wl-copy >/dev/null || exit 0
self=$0
wl-paste --type text --watch "$self" --out &

last=$(vmware-rpctool "info-get guestinfo.larp.hostclip" 2>/dev/null)
while :; do
    v=$(vmware-rpctool "info-get guestinfo.larp.hostclip" 2>/dev/null)
    if [ -n "$v" ] && [ "$v" != "$last" ]; then
        last=$v
        printf '%s' "$v" | base64 -d 2>/dev/null | wl-copy --type text/plain
    fi
    sleep 0.3
done

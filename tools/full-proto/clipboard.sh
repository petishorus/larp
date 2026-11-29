#!/bin/sh
# larp-clipboard: share the text clipboard between Hyprland and Windows (LARP Full window).
#
# VMware Tools only share the clipboard with X11 desktops, so LARP Full carries it itself through
# VMware Tools guest variables (no network, no shared folder):
#   - guest -> Windows: every change of the Wayland clipboard (wl-paste --watch) goes to the LARP
#     Full window through larp-bridge, which puts it on the Windows clipboard at once; it is also
#     stored, base64, in guestinfo.larp.clip, read by the window when it loses focus (no bridge).
#   - Windows -> guest: when the LARP Full window gets focus back, it writes the Windows clipboard
#     to guestinfo.larp.hostclip if it changed; this script polls it and copies it with wl-copy.
# Text only (through guestinfo: up to 48 KB per copy). Started by the protected Hyprland base (linux/full/hyprland.lua).
#   larp-clipboard          run both directions
#   larp-clipboard --out    (internal) called by wl-paste --watch with the clipboard on stdin
MAX=49152

if [ "$1" = "--out" ]; then
    tmp=$(mktemp) || exit 0
    cat > "$tmp"
    # Straight to the Windows clipboard through larp-bridge (any size, at once); the guest variable
    # stays the way when the bridge is not connected (read when the window loses focus).
    "$HOME/.local/bin/larp-bridge" clip-set < "$tmp" >/dev/null 2>&1
    if [ "$(wc -c < "$tmp")" -le $MAX ]; then
        vmware-rpctool "info-set guestinfo.larp.clip $(base64 -w 0 < "$tmp")" >/dev/null 2>&1
    fi
    rm -f "$tmp"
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

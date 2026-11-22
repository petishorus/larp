#!/usr/bin/env bash
# =============================================================================
#  WSL Desktop — experimental transport: the desktop runs inside a Xephyr window
#  displayed by WSLg (Windows' built-in Linux GUI support) instead of Remote Desktop.
#  Usage: wsld-xephyr-session [--fullscreen] [WIDTHxHEIGHT]
# =============================================================================
set -u
STATE="$HOME/.config/wsl-desktop"
SIZE="2400x1440"; FULL=""
for a in "$@"; do case "$a" in --fullscreen) FULL="-fullscreen" ;; *x*) SIZE="$a" ;; esac; done
[ -n "${DISPLAY:-}" ] || { echo "WSLg is not available (no DISPLAY)."; exit 1; }
command -v Xephyr >/dev/null || { echo "Xephyr missing: sudo apt install xserver-xephyr"; exit 1; }

# A free display number
D=20; while [ -e "/tmp/.X11-unix/X$D" ] || [ -e "/tmp/.X$D-lock" ]; do D=$((D+1)); done

Xephyr ":$D" -title "WSL Desktop" -screen "$SIZE" $FULL -resizeable -dpi 96 -ac -br -noreset >/tmp/wsld-xephyr.log 2>&1 &
XPID=$!
for _ in $(seq 50); do [ -e "/tmp/.X11-unix/X$D" ] && break; sleep 0.1; done

# Same session as Remote Desktop (~/.xsession), only the display changes
env -u WAYLAND_DISPLAY DISPLAY=":$D" XRDP_SESSION= bash "$HOME/.xsession" >/tmp/wsld-xephyr-session.log 2>&1 &
SPID=$!
wait "$XPID"
kill "$SPID" 2>/dev/null
pkill -u "$USER" -f "DISPLAY=:$D" 2>/dev/null
exit 0

#!/usr/bin/env bash
# =============================================================================
#  WSL Desktop — WSLg transport: the desktop runs inside a Xephyr window shown by
#  WSLg (Windows' built-in Linux GUI support). Smoother than Remote Desktop.
#  Usage: wsld-xephyr-session WIDTHxHEIGHT
#  The Windows launcher handles window / full screen (it resizes the window;
#  Xephyr is resizeable, so the desktop follows without restarting).
# =============================================================================
set -u
SIZE="${1:-2400x1440}"
[ -n "${DISPLAY:-}" ] || { echo "WSLg is not available (no DISPLAY)."; exit 1; }
command -v Xephyr >/dev/null || { echo "Xephyr missing: sudo apt install xserver-xephyr"; exit 1; }

# Free display number
D=20; while [ -e "/tmp/.X11-unix/X$D" ] || [ -e "/tmp/.X$D-lock" ]; do D=$((D+1)); done

Xephyr ":$D" -title "WSL Desktop" -screen "$SIZE" -resizeable -no-host-grab -dpi 96 -ac -br -noreset \
  >/tmp/wsld-xephyr.log 2>&1 &
XPID=$!
for _ in $(seq 50); do [ -e "/tmp/.X11-unix/X$D" ] && break; sleep 0.1; done

# Same session as Remote Desktop (~/.xsession). XRDP_SESSION marks "inside the desktop"
# so that "rice apply" run from a desktop terminal closes the desktop only at the end.
env -u WAYLAND_DISPLAY DISPLAY=":$D" XRDP_SESSION=1 WSLD_TRANSPORT=wslg bash "$HOME/.xsession" \
  >/tmp/wsld-xephyr-session.log 2>&1 &
SPID=$!

# Ends when the session ends (log out, rice applied) or the window is closed
while kill -0 "$XPID" 2>/dev/null && kill -0 "$SPID" 2>/dev/null; do sleep 0.5; done
kill "$SPID" "$XPID" 2>/dev/null
pkill -u "$USER" -x xfce4-session 2>/dev/null
exit 0

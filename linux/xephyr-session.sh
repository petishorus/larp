#!/usr/bin/env bash
# =============================================================================
#  WSL Desktop — WSLg transport: the desktop runs inside a Xephyr window shown by
#  WSLg (Windows' built-in Linux GUI support). Smoother than Remote Desktop.
#  Usage: wsld-xephyr-session WIDTHxHEIGHT [full]
#  The window (title bar, move, resize, full screen) is wsld-frame.py; Xephyr is
#  embedded in it and resizeable, so the desktop follows. Ctrl+Alt+F toggles full screen.
# =============================================================================
set -u
SIZE="${1:-2400x1440}"; MODE="${2:-}"; HOST="${DISPLAY:-}"
[ -n "${DISPLAY:-}" ] || { echo "WSLg is not available (no DISPLAY)."; exit 1; }
command -v Xephyr >/dev/null || { echo "Xephyr missing: sudo apt install xserver-xephyr"; exit 1; }

# If WSLg's own hi-DPI scaling is off (.wslgconfig), WSLg shows pixels 1:1: draw the
# desktop at full resolution and let XFCE scale it (sharp). Otherwise WSLg upscales x2.
SCALE=1; [ -f "$HOME/.config/wsl-desktop/display.conf" ] && . "$HOME/.config/wsl-desktop/display.conf"
NATIVE=0
if grep -qsE 'enable_hi_dpi_support *= *0|debug_desktop_scaling_factor *= *100' /mnt/wslg/weston.log; then
  NATIVE=1
  if [ "$SCALE" -gt 1 ]; then w=${SIZE%x*}; h=${SIZE#*x}; SIZE="$((w*SCALE))x$((h*SCALE))"; fi
fi

# Free display number
D=20; while [ -e "/tmp/.X11-unix/X$D" ] || [ -e "/tmp/.X$D-lock" ]; do D=$((D+1)); done

# The window: our own title bar + the desktop (Xephyr embedded). GDK_SCALE: the bar's scale
# when WSLg shows pixels 1:1 (sharp mode), 1 when WSLg scales by itself.
GS=1; [ "$NATIVE" = 1 ] && GS=$SCALE
FULL=""; [ "$MODE" = "full" ] && FULL="--full"
GDK_SCALE=$GS GDK_BACKEND=x11 python3 "$HOME/.local/share/wsl-desktop/linux/wsld-frame.py" \
  --xephyr-display ":$D" --size "$SIZE" $FULL >/tmp/wsld-frame.log 2>&1 &
XPID=$!
for _ in $(seq 100); do [ -e "/tmp/.X11-unix/X$D" ] && break; sleep 0.1; done
# Clipboard shared with Windows (through WSLg's display)
bash "$HOME/.local/share/wsl-desktop/linux/clipboard-sync.sh" ":$D" "$HOST" >/dev/null 2>&1 &
# The dock does not follow screen size changes: restart it when the window is resized
( last=""; while kill -0 "$XPID" 2>/dev/null; do
    cur=$(xdpyinfo -display ":$D" 2>/dev/null | awk '/dimensions/{print $2; exit}')
    if [ -n "$last" ] && [ "$cur" != "$last" ] && pgrep -u "$USER" -x plank >/dev/null; then
      sleep 0.5; pkill -u "$USER" -x plank; DISPLAY=":$D" setsid plank >/dev/null 2>&1 &
    fi
    last=$cur; sleep 1
  done ) &

# Same session as Remote Desktop (~/.xsession). XRDP_SESSION marks "inside the desktop"
# so that "rice apply" run from a desktop terminal closes the desktop only at the end.
env -u WAYLAND_DISPLAY DISPLAY=":$D" XRDP_SESSION=1 WSLD_TRANSPORT=wslg WSLD_WSLG_NATIVE=$NATIVE WSLD_HOST_DISPLAY="$HOST" bash "$HOME/.xsession" \
  >/tmp/wsld-xephyr-session.log 2>&1 &
SPID=$!

# Ends when the session ends (log out, rice applied) or the window is closed
while kill -0 "$XPID" 2>/dev/null && kill -0 "$SPID" 2>/dev/null; do sleep 0.5; done
kill "$SPID" "$XPID" 2>/dev/null
pkill -u "$USER" -x xfce4-session 2>/dev/null
pkill -u "$USER" -f "Xephyr :$D" 2>/dev/null
exit 0

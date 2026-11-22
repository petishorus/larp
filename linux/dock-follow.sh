#!/usr/bin/env bash
# WSL Desktop — the dock (Plank) and eww widgets do not follow screen size changes (window
# resized, full screen): restart / reload them when the size changes. Started by ~/.xsession.
# Also makes sure the clipboard sync runs for this session.
# Clipboard shared with Windows: (re)start it with each session if it is not running
if [ "${WSLD_TRANSPORT:-}" = "wslg" ] && [ -n "${WSLD_HOST_DISPLAY:-}" ]; then
  setsid bash "$HOME/.local/share/wsl-desktop/linux/clipboard-sync.sh" "$DISPLAY" "$WSLD_HOST_DISPLAY" >/dev/null 2>&1 &
fi
last=""
while xset q >/dev/null 2>&1; do
  cur=$(xdpyinfo 2>/dev/null | awk '/dimensions/{print $2; exit}')
  if [ -n "$last" ] && [ -n "$cur" ] && [ "$cur" != "$last" ]; then
    sleep 0.6
    if pgrep -u "$USER" -x plank >/dev/null; then pkill -u "$USER" -x plank; sleep 0.3; setsid plank >/dev/null 2>&1 & fi
    # eww windows are sized in % of the screen: reopen them at the new size
    [ -x "$HOME/.local/bin/eww" ] && "$HOME/.local/bin/eww" ping >/dev/null 2>&1 && "$HOME/.local/bin/eww" reload >/dev/null 2>&1
    cur=$(xdpyinfo 2>/dev/null | awk '/dimensions/{print $2; exit}')
  fi
  last=$cur; sleep 1
done

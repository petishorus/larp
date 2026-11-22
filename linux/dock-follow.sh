#!/usr/bin/env bash
# WSL Desktop — the dock (Plank) does not follow screen size changes (window resized,
# full screen): restart it in the session when the size changes. Started by ~/.xsession.
last=""
while xset q >/dev/null 2>&1; do
  cur=$(xdpyinfo 2>/dev/null | awk '/dimensions/{print $2; exit}')
  if [ -n "$last" ] && [ -n "$cur" ] && [ "$cur" != "$last" ] && pgrep -u "$USER" -x plank >/dev/null; then
    sleep 0.6
    pkill -u "$USER" -x plank; sleep 0.3
    setsid plank >/dev/null 2>&1 &
    cur=$(xdpyinfo 2>/dev/null | awk '/dimensions/{print $2; exit}')
  fi
  last=$cur; sleep 1
done

#!/usr/bin/env bash
# WSL Desktop — WSLg transport: share the clipboard (text) between the desktop
# (Xephyr display, its own clipboard) and WSLg's display, which WSLg syncs with Windows.
# Usage: clipboard-sync.sh <desktop display> <wslg display>
IN="$1"; OUT="$2"
get() { timeout 1 xclip -display "$1" -selection clipboard -o -t UTF8_STRING 2>/dev/null 9>&-; }
put() { printf '%s' "$2" | xclip -display "$1" -selection clipboard -i >/dev/null 2>&1 9>&-; }   # 9>&-: the xclip that stays to serve the text must not keep the lock
# Only one copy per desktop display (a restarted session must not stack them)
exec 9>"/tmp/wsld-clipboard-${IN#:}.lock"; flock -n 9 || exit 0
# Wait for the desktop's X server: its socket appears before it accepts connections
for _ in $(seq 100); do xset -display "$IN" q >/dev/null 2>&1 && break; sleep 0.2; done
last=""; fails=0
while :; do
  # Stop only when the display is really gone (5 failed checks in a row), not on a hiccup
  if ! xset -display "$IN" q >/dev/null 2>&1; then
    fails=$((fails + 1)); [ "$fails" -ge 5 ] && exit 0; sleep 1; continue
  fi
  fails=0
  a=$(get "$IN"); b=$(get "$OUT")
  if [ -n "$a" ] && [ "$a" != "$last" ] && [ "$a" != "$b" ]; then last=$a; put "$OUT" "$a"
  elif [ -n "$b" ] && [ "$b" != "$last" ] && [ "$b" != "$a" ]; then last=$b; put "$IN" "$b"
  fi
  sleep 0.4
done

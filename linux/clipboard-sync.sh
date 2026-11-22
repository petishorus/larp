#!/usr/bin/env bash
# WSL Desktop — WSLg transport: share the clipboard (text) between the desktop
# (Xephyr display, its own clipboard) and WSLg's display, which WSLg syncs with Windows.
# Usage: clipboard-sync.sh <desktop display> <wslg display>
IN="$1"; OUT="$2"
get() { timeout 1 xclip -display "$1" -selection clipboard -o -t UTF8_STRING 2>/dev/null; }
put() { printf '%s' "$2" | xclip -display "$1" -selection clipboard -i >/dev/null 2>&1; }
last=""
while xset -display "$IN" q >/dev/null 2>&1; do
  a=$(get "$IN"); b=$(get "$OUT")
  if [ -n "$a" ] && [ "$a" != "$last" ] && [ "$a" != "$b" ]; then last=$a; put "$OUT" "$a"
  elif [ -n "$b" ] && [ "$b" != "$last" ] && [ "$b" != "$a" ]; then last=$b; put "$IN" "$b"
  fi
  sleep 0.4
done

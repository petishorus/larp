#!/bin/sh
# eww kit: lock the desktop (i3lock if the rice installs it, else the XFCE locker)
if command -v i3lock >/dev/null 2>&1; then
  img=/tmp/kit-lock-$(id -u).png
  if command -v import >/dev/null 2>&1 && import -window root -resize 10% -resize 1000% "$img" 2>/dev/null; then
    exec i3lock -n -i "$img"
  fi
  exec i3lock -n -c 101418
fi
exec xflock4

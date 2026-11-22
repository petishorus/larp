#!/usr/bin/env bash
# WSL Desktop: shows the wallpaper of ~/.config/wsl-desktop/wallpaper.conf (live session needed).
# WP = image or folder (random rotation every CYCLE minutes when CYCLE > 0).
STATE="$HOME/.config/wsl-desktop"
WP=""; CYCLE=0
[ -f "$STATE/wallpaper.conf" ] && . "$STATE/wallpaper.conf"
[ -n "$WP" ] || exit 0
if [ -d "$WP" ]; then IMG=$(ls "$WP"/*.{png,jpg,jpeg,webp} 2>/dev/null | head -1); else IMG="$WP"; fi
for mon in $(xrandr --listmonitors | awk 'NR>1{print $4}'); do
  for ws in 0 1 2 3; do
    b="/backdrop/screen0/monitor$mon/workspace$ws"
    xfconf-query -c xfce4-desktop -p "$b/last-image"  -n -t string -s "$IMG"
    xfconf-query -c xfce4-desktop -p "$b/image-style" -n -t int    -s 5
    if [ -d "$WP" ] && [ "${CYCLE:-0}" -gt 0 ]; then
      xfconf-query -c xfce4-desktop -p "$b/backdrop-cycle-enable"       -n -t bool -s true
      xfconf-query -c xfce4-desktop -p "$b/backdrop-cycle-period"       -n -t int  -s 1
      xfconf-query -c xfce4-desktop -p "$b/backdrop-cycle-timer"        -n -t uint -s "$CYCLE"
      xfconf-query -c xfce4-desktop -p "$b/backdrop-cycle-random-order" -n -t bool -s true
    else
      xfconf-query -c xfce4-desktop -p "$b/backdrop-cycle-enable" -n -t bool -s false
    fi
  done
done

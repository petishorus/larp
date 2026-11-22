#!/usr/bin/env bash
# WSL Desktop — réglages appliqués à la 1re ouverture du bureau (session active requise) :
# fond d'écran (~/.config/wsl-desktop/wallpaper.conf), dock Plank, raccourcis en Alt.
STATE="$HOME/.config/wsl-desktop"
WP=""; CYCLE=0
[ -f "$STATE/wallpaper.conf" ] && . "$STATE/wallpaper.conf"
if [ -n "$WP" ]; then
  if [ -d "$WP" ]; then IMG=$(ls "$WP"/*.{png,jpg,jpeg} 2>/dev/null | head -1); else IMG="$WP"; fi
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
fi

D=net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/
gsettings set $D position 'bottom'
gsettings set $D alignment 'center'
gsettings set $D theme 'Transparent'
gsettings set $D icon-size 44
gsettings set $D zoom-enabled true
gsettings set $D zoom-percent 140
gsettings set $D hide-mode 'intelligent'
gsettings set $D show-dock-item false

K=xfce4-keyboard-shortcuts
xfconf-query -c $K -p '/commands/custom/<Alt>Return' -n -t string -s 'xfce4-terminal'
xfconf-query -c $K -p '/commands/custom/<Alt>space'  -n -t string -s 'xfce4-popup-whiskermenu'
xfconf-query -c $K -p '/commands/custom/<Alt>e'      -n -t string -s 'thunar'
# Ctrl+Alt+F : fenêtre <-> plein écran (le lanceur Windows surveille ce fichier)
xfconf-query -c $K -p '/commands/custom/<Primary><Alt>f' -n -t string -s "sh -c 'd=\$(cat \$HOME/.config/wsl-desktop/winapp 2>/dev/null) && touch \"\$d/toggle\"'"

#!/usr/bin/env bash
# WSL Cyber Desktop — réglages appliqués une fois, à la 1re ouverture de session
# (fond d'écran + rotation, dock, raccourcis Alt). Se désactive ensuite.
sleep 5
WPD="$HOME/.config/wallpapers/hacker"; FIRST="$WPD/01-matrix.png"
for mon in $(xrandr --listmonitors | awk 'NR>1{print $4}'); do
  for ws in 0 1 2 3; do
    b="/backdrop/screen0/monitor$mon/workspace$ws"
    xfconf-query -c xfce4-desktop -p "$b/last-image"            -n -t string -s "$FIRST"
    xfconf-query -c xfce4-desktop -p "$b/image-style"           -n -t int    -s 5
    xfconf-query -c xfce4-desktop -p "$b/backdrop-cycle-enable" -n -t bool   -s true
    xfconf-query -c xfce4-desktop -p "$b/backdrop-cycle-period" -n -t int    -s 1
    xfconf-query -c xfce4-desktop -p "$b/backdrop-cycle-timer"  -n -t uint   -s 20
    xfconf-query -c xfce4-desktop -p "$b/backdrop-cycle-random-order" -n -t bool -s true
  done
done
xfconf-query -c xfce4-desktop -p /desktop-icons/style -n -t int -s 0
D=net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/
gsettings set $D theme 'Transparent'; gsettings set $D icon-size 40
gsettings set $D zoom-enabled true;   gsettings set $D zoom-percent 135
gsettings set $D hide-mode 'intelligent'
K=xfce4-keyboard-shortcuts
xfconf-query -c $K -p '/commands/custom/<Alt>Return' -n -t string -s 'xfce4-terminal'
xfconf-query -c $K -p '/commands/custom/<Alt>space'  -n -t string -s 'xfce4-popup-whiskermenu'
xfconf-query -c $K -p '/commands/custom/<Alt>e'      -n -t string -s 'thunar'
xfconf-query -c $K -p '/commands/custom/<Alt>m'      -n -t string -s 'xfce4-terminal --fullscreen -x cmatrix -b -C green'
rm -f "$HOME/.config/autostart/cyber-firstrun.desktop"

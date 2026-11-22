#!/usr/bin/env bash
# WSL Desktop: settings applied the first time the desktop opens (needs the live session):
# wallpaper (~/.config/wsl-desktop/wallpaper.conf), Plank dock, Alt shortcuts.
"$HOME/.local/share/wsl-desktop/linux/base/wallpaper.sh"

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
# Ctrl+Alt+F: window <-> full screen (handled by the Windows launcher)
xfconf-query -c $K -p '/commands/custom/<Primary><Alt>f' -n -t string -s "$HOME/.local/bin/wsld-toggle-fullscreen"

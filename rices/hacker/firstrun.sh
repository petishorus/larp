#!/usr/bin/env bash
# Rice hacker — à la 1re ouverture du bureau : raccourci Alt+M (pluie matrix plein écran)
xfconf-query -c xfce4-keyboard-shortcuts -p '/commands/custom/<Alt>m' -n -t string \
  -s 'xfce4-terminal --fullscreen -x cmatrix -b -C green'

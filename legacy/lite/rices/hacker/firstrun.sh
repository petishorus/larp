#!/usr/bin/env bash
# hacker rice: first time the desktop opens, add Alt+M (full-screen matrix rain)
xfconf-query -c xfce4-keyboard-shortcuts -p '/commands/custom/<Alt>m' -n -t string \
  -s 'xfce4-terminal --fullscreen -x cmatrix -b -C green'

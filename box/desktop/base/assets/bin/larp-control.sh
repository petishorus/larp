#!/usr/bin/env bash
# Jade & Tide — open / close the control center (installed as ~/.local/bin/larp-control).
# It lives in Quickshell (assets/quickshell/), started with the desktop; started here if it is not.
qs ipc call control toggle 2>/dev/null && exit 0
pgrep -x qs >/dev/null || pgrep -x quickshell >/dev/null || { setsid qs >/dev/null 2>&1 & sleep 1; }
qs ipc call control open >/dev/null 2>&1

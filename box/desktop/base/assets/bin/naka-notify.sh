#!/usr/bin/env bash
# Jade & Tide — the notification button of the bar (installed as ~/.local/bin/naka-notify)
#   naka-notify bar       one line of JSON for waybar (bell, or a crossed bell in do not disturb)
#   naka-notify dnd       do not disturb on / off
#   naka-notify history   show the last notification again (again: the one before)
#   naka-notify clear     dismiss every notification on screen
set -u
case "${1:-bar}" in
  bar)
    if makoctl mode 2>/dev/null | grep -qx do-not-disturb; then
      echo '{"text": "󰂛", "class": "dnd", "tooltip": "Do not disturb: on (click to turn it off)\nRight click: the last notification again"}'
    else
      echo '{"text": "󰂚", "class": "on", "tooltip": "Notifications (click: do not disturb)\nRight click: the last notification again"}'
    fi ;;
  dnd)
    makoctl mode -t do-not-disturb >/dev/null 2>&1
    pkill -RTMIN+9 waybar 2>/dev/null ;;
  history) makoctl restore 2>/dev/null ;;
  clear) makoctl dismiss -a 2>/dev/null ;;
  *) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac

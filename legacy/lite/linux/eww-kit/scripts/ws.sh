#!/bin/sh
# eww kit: the workspaces, as JSON [{"n":1,"active":true}, …]
n=$(xprop -root _NET_NUMBER_OF_DESKTOPS 2>/dev/null | awk '{print $3}')
cur=$(xprop -root _NET_CURRENT_DESKTOP 2>/dev/null | awk '{print $3}')
n=${n:-4}; [ "$n" -gt 9 ] 2>/dev/null && n=9
out=""; i=0
while [ "$i" -lt "${n:-4}" ]; do
  [ "$i" = "${cur:-0}" ] && a=true || a=false
  out="$out${out:+,}{\"n\":$((i + 1)),\"active\":$a}"; i=$((i + 1))
done
echo "[$out]"

#!/bin/sh
# eww: which of the 4 workspaces is active, as a JSON list of booleans
cur=$(xprop -root _NET_CURRENT_DESKTOP 2>/dev/null | awk '{print $3}')
out=""; for i in 0 1 2 3; do [ "$i" = "${cur:-0}" ] && v=true || v=false; out="$out${out:+,}$v"; done
echo "[$out]"

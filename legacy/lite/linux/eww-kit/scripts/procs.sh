#!/bin/sh
# eww: the 4 processes using the most CPU, as JSON [{"name","cpu","mem"}]
ps -eo pcpu,pmem,comm --sort=-pcpu --no-headers 2>/dev/null | grep -v -E ' (ps|sh|procs.sh)$' | head -4 |
awk 'BEGIN{printf "["} {gsub(/"/,"",$3); printf "%s{\"name\":\"%s\",\"cpu\":%d,\"mem\":\"%.1f\"}", (NR>1?",":""), substr($3,1,18), ($1>100?100:$1), $2} END{print "]"}'

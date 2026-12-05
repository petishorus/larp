#!/bin/sh
# eww: which dock apps are running, as JSON booleans
r() { pgrep -u "$(id -u)" -x "$1" >/dev/null 2>&1 && echo true || echo false; }
f=false; pgrep -u "$(id -u)" -f 'firefox|chrom' >/dev/null 2>&1 && f=true
printf '{"term":%s,"web":%s,"files":%s,"edit":%s,"mon":%s,"set":%s}\n' \
  "$(r xfce4-terminal)" "$f" "$(r thunar)" "$(r mousepad)" "$(r xfce4-taskmanager)" "$(r xfce4-settings-manager)"

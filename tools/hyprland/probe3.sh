#!/usr/bin/env bash
# Nakaniwa — Hyprland probe 3/4 (throwaway Ubuntu 26.04 instance only). Usage: probe3.sh [report folder]
# WSLg's compositor has no zwp_linux_dmabuf_v1, which Hyprland needs to run nested.
# Idea: put a compositor that HAS it in between (Weston, X11 backend, GL renderer), shown as a
# window by WSLg, and run Hyprland inside it. Report written straight to the Windows folder.
set -u
B=${1:-$HOME}
out=$B/hypr-probe3.txt; : >"$out"
say() { printf '%s\n' "$*" | tee -a "$out"; }
sudo apt-get install -y -qq weston wayland-utils kitty >/dev/null 2>&1 && say "weston $(weston --version 2>&1)"

cfg=$(mktemp -d)/hyprland.conf
cat >"$cfg" <<'EOF'
monitor=,1600x900,auto,1
exec-once = kitty
debug { disable_logs = false }
decoration { rounding = 12
  blur { enabled = true } }
EOF

attempt() {   # attempt <label> <env…>   — Weston in X11 (WSLg Xwayland), then Hyprland inside
  local label=$1; shift
  say ""; say "=================== $label"
  pkill -x weston 2>/dev/null; sleep 1
  env "$@" weston --backend=x11 --renderer=gl --width=1600 --height=900 --socket=wl-nest \
    >"/tmp/weston-$label.log" 2>&1 &
  sleep 4
  if ! [ -S "$XDG_RUNTIME_DIR/wl-nest" ]; then
    say "weston did not start:"; tail -15 "/tmp/weston-$label.log" | tee -a "$out"; return
  fi
  say "weston renderer: $(grep -iE 'GL renderer|EGL|using.*renderer' "/tmp/weston-$label.log" | head -3 | tr '\n' ' ')"
  if WAYLAND_DISPLAY=wl-nest wayland-info 2>/dev/null | grep -q zwp_linux_dmabuf_v1; then
    say "dmabuf: YES — main device: $(WAYLAND_DISPLAY=wl-nest wayland-info 2>/dev/null | grep -m1 -i 'main device' | xargs)"
  else
    say "dmabuf: NO (Hyprland will refuse this one too)"
  fi
  say "--- Hyprland inside (20 s; a window with a terminal should appear in the Weston window)"
  rm -rf "$XDG_RUNTIME_DIR/hypr"
  env "$@" WAYLAND_DISPLAY=wl-nest timeout 20 Hyprland -c "$cfg" >/tmp/h.log 2>&1
  say "exit $?  (124 = still running after 20 s = IT WORKS)"
  local log; log=$(ls -t "$XDG_RUNTIME_DIR"/hypr/*/hyprland.log 2>/dev/null | head -1)
  grep -iE "aquamarine|backend|renderer|egl|gbm|dmabuf|fail|error|fps|GL_RENDERER" "${log:-/tmp/h.log}" \
    | grep -v "hookSystem" | head -40 | tee -a "$out"
  pkill -x weston 2>/dev/null
}
attempt software
attempt gpu-d3d12 GALLIUM_DRIVER=d3d12
say ""; say "done — report in $B/hypr-probe3.txt"

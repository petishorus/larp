#!/usr/bin/env bash
# The WSL side of the viewer prototype: start Hyprland headless on the GPU (patched aquamarine,
# Mesa d3d12) if it is not running yet, give it an output named LARP-1, then run larp-stream,
# which connects to the viewer. LarpView.exe starts this through wsl.exe; by hand:
#   bash tools/wsl-gpu/session.sh [--port 50600] [other larp-stream options]
#   bash tools/wsl-gpu/session.sh --hyprland-only      # start Hyprland and stop there
#   bash tools/wsl-gpu/session.sh --restart ...        # stop a running Hyprland first
# LARP_NO_SHIM=1: Hyprland without dxg-dmabuf-shim.so (larp-stream then needs --shm).
# Needs: build.sh run once, aquamarine with aquamarine-headless-d3d12.patch in $AQ_LIB.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
AQ_LIB="${AQ_LIB:-/opt/aqp/lib}"
BUILD="${LARP_BUILD:-$HOME/.cache/larp-stream}"
LOG="${XDG_RUNTIME_DIR:-/tmp}/larp-hyprland.log"
only=0
if [ "${1:-}" = "--restart" ]; then
  shift
  pkill -x Hyprland; sleep 1; pkill -9 -x Hyprland
fi
if [ "${1:-}" = "--hyprland-only" ]; then shift; only=1; fi
[ -x "$BUILD/larp-stream" ] || { echo "session: $BUILD/larp-stream missing, run tools/wsl-gpu/build.sh" >&2; exit 1; }
[ -e "$AQ_LIB/libaquamarine.so" ] || { echo "session: patched aquamarine not found in $AQ_LIB" >&2; exit 1; }

instance() { hyprctl instances -j 2>/dev/null | python3 -c '
import json, sys
for i in json.load(sys.stdin):
    print(i["instance"], i["wl_socket"]); break' 2>/dev/null; }

read -r SIG SOCK < <(instance) || true
if [ -z "${SIG:-}" ]; then
  echo "session: starting Hyprland (log: $LOG)" >&2
  # Not nested in WSLg: no WAYLAND_DISPLAY / DISPLAY, so aquamarine falls back to headless.
  # The shim lets Hyprland take larp-stream's d3d12 capture buffers (see dxg-dmabuf-shim.c).
  shim="$BUILD/dxg-dmabuf-shim.so"
  [ -n "${LARP_NO_SHIM:-}" ] && shim=""
  env -u WAYLAND_DISPLAY -u DISPLAY GALLIUM_DRIVER=d3d12 AQ_HEADLESS_RENDER_NODE=/dev/dri/renderD128 \
    LD_LIBRARY_PATH="$AQ_LIB" LD_PRELOAD="$shim" \
    setsid Hyprland --config "$here/hyprland.conf" >"$LOG" 2>&1 < /dev/null &
  for _ in $(seq 100); do
    read -r SIG SOCK < <(instance) || true
    [ -n "${SIG:-}" ] && [ -S "$XDG_RUNTIME_DIR/hypr/$SIG/.socket.sock" ] && break
    sleep 0.1
  done
  [ -n "${SIG:-}" ] || { echo "session: Hyprland did not start, see $LOG" >&2; tail -20 "$LOG" >&2; exit 1; }
fi
export HYPRLAND_INSTANCE_SIGNATURE="$SIG" WAYLAND_DISPLAY="$SOCK"
echo "session: Hyprland $SIG on $SOCK" >&2

if ! hyprctl monitors -j | grep -q '"name": "LARP-1"'; then
  hyprctl output create headless LARP-1 >/dev/null
  sleep 0.3
fi
[ "$only" = 1 ] && exit 0
# larp-stream allocates its capture buffers with GBM: Mesa must use d3d12 for the render node.
export GALLIUM_DRIVER=d3d12
exec "$BUILD/larp-stream" --output LARP-1 "$@"

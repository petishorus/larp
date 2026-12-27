#!/usr/bin/env bash
# The WSL side of the viewer: start Hyprland headless on the GPU (patched aquamarine, Mesa d3d12)
# if it is not running yet, give it an output named LARP-1, then run larp-stream, which connects
# to the viewer. LarpView.exe starts this through wsl.exe; by hand:
#   bash box/linux/session.sh [--full] [--port 50600] [other larp-stream options]
#   bash box/linux/session.sh --hyprland-only      # start Hyprland and stop there
#   bash box/linux/session.sh --restart ...        # stop a running Hyprland first
# --full: LARP on WSL (setup-wsl.sh): Hyprland's own config (~/.config/hypr/hyprland.lua, the
#   protected base and the rice), log ~/.cache/wsl-desktop/hyprland.log, monitor set in Lua at scale LARP_SCALE
#   (default 2, as in the VM). Without it: the prototype's config (hyprland.conf, Hyprland 0.53).
# LARP_NO_SHIM=1: Hyprland without dxg-dmabuf-shim.so (larp-stream then needs --shm).
# Needs: build.sh run once, aquamarine with aquamarine-headless-d3d12.patch in $AQ_LIB.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
AQ_LIB="${AQ_LIB:-/opt/aqp/lib}"
BUILD="${LARP_BUILD:-$HOME/.cache/larp-stream}"
full=0 only=0 restart=0
while [ $# -gt 0 ]; do
  case "$1" in
    --full) full=1 ;;
    --restart) restart=1 ;;
    --hyprland-only) only=1 ;;
    *) break ;;
  esac
  shift
done
if [ "$full" = 1 ]; then LOG="$HOME/.cache/wsl-desktop/hyprland.log"; mkdir -p "${LOG%/*}"; rm -f "$HOME/hyprland.log"; else LOG="${XDG_RUNTIME_DIR:-/tmp}/larp-hyprland.log"; fi
# Which GPU Mesa d3d12 uses (part of the adapter's name, e.g. NVIDIA or AMD; default: Windows'
# choice): LARP_GPU, else ~/.config/wsl-desktop/full/gpu. Hyprland and larp-stream must use the
# same one (they share the capture buffers), so it is exported for both.
gpu="${LARP_GPU:-$(cat "$HOME/.config/wsl-desktop/full/gpu" 2>/dev/null)}"
[ -n "$gpu" ] && export MESA_D3D12_DEFAULT_ADAPTER_NAME="$gpu"
if [ "$restart" = 1 ]; then
  pkill -x start-hyprland; pkill -x Hyprland; sleep 1; pkill -9 -x Hyprland
fi
[ -x "$BUILD/larp-stream" ] || { echo "session: $BUILD/larp-stream missing, run box/linux/build.sh" >&2; exit 1; }
[ -e "$AQ_LIB/libaquamarine.so" ] || { echo "session: patched aquamarine not found in $AQ_LIB" >&2; exit 1; }

instance() { hyprctl instances -j 2>/dev/null | python3 -c '
import json, sys
for i in json.load(sys.stdin):
    print(i["instance"], i["wl_socket"]); break' 2>/dev/null; }

read -r SIG SOCK < <(instance) || true
if [ -z "${SIG:-}" ]; then
  # /dev is shared by every WSL instance: when another one starts (Ubuntu's udev), /dev/dri/card0
  # gets its "video" group, gid 44, which is no group here; Hyprland then cannot open it and
  # aborts at start. Give this user access again (an ACL entry, nothing else changes).
  if [ -e /dev/dri/card0 ] && ! { [ -r /dev/dri/card0 ] && [ -w /dev/dri/card0 ]; }; then
    sudo -n setfacl -m "u:$(id -un):rw" /dev/dri/card0 2>/dev/null ||
      echo "session: no access to /dev/dri/card0 (see docs/wsl-gpu/full-on-wsl.md)" >&2
  fi
  # XWayland: WSLg mounts its own read-only /tmp/.X11-unix (writable by others, no sticky bit),
  # so Hyprland refuses to start XWayland and X11-only programs cannot run. Replace it, in this
  # instance only, by a plain 1777 directory. The mount is "shared" with WSLg: make it private
  # first, so the unmount does not spread to the other instances.
  if mountpoint -q /tmp/.X11-unix 2>/dev/null; then
    { sudo -n mount --make-private /tmp/.X11-unix && sudo -n umount /tmp/.X11-unix &&
      sudo -n chmod 1777 /tmp/.X11-unix; } 2>/dev/null ||
      echo "session: could not free /tmp/.X11-unix, X11 programs will not run" >&2
  fi
  # Hyprland's headless backend needs the vgem render node, which WSL's kernel has since WSL 3.0.5:
  # without it aquamarine fails with "CBackend::create() failed!"
  if [ ! -e /dev/dri/renderD128 ]; then
    echo "session: no GPU render node (/dev/dri/renderD128): WSL 3.0.5 or later is needed. In Windows: wsl --update, then wsl --shutdown, then open LARP again." >&2
    exit 1
  fi
  echo "session: starting Hyprland (log: $LOG)" >&2
  # Not nested in WSLg: no WAYLAND_DISPLAY / DISPLAY, so aquamarine falls back to headless.
  # The shim lets Hyprland take larp-stream's d3d12 capture buffers (see dxg-dmabuf-shim.c).
  shim="$BUILD/dxg-dmabuf-shim.so"
  [ -n "${LARP_NO_SHIM:-}" ] && shim=""
  config=(--config "$here/hyprland.conf")
  if [ "$full" = 1 ]; then
    config=()
    cd "$HOME" || exit 1
    [ -d "$HOME/.local/bin" ] && PATH="$HOME/.local/bin:$PATH"
  fi
  # Hyprland 0.57 warns on screen when it is not started by its watchdog (as in the VM).
  launch=(Hyprland)
  command -v start-hyprland >/dev/null && launch=(start-hyprland --)
  env -u WAYLAND_DISPLAY -u DISPLAY GALLIUM_DRIVER=d3d12 AQ_HEADLESS_RENDER_NODE=/dev/dri/renderD128 \
    LD_LIBRARY_PATH="$AQ_LIB" LD_PRELOAD="$shim" \
    setsid "${launch[@]}" "${config[@]}" >"$LOG" 2>&1 < /dev/null &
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
# Commands larp-stream runs for the window (bench, notices) belong to this Hyprland, not to WSLg's
# X server: without this, an X11 program started that way opens in a WSLg window instead.
unset DISPLAY
extra=()
[ "$full" = 1 ] && extra=(--lua --scale "${LARP_SCALE:-auto}")
exec "$BUILD/larp-stream" --output LARP-1 "${extra[@]}" "$@"

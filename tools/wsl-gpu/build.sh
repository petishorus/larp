#!/usr/bin/env bash
# Build larp-stream (the Linux half of the WSL viewer prototype) and dxg-dmabuf-shim.so (preloaded
# into Hyprland) into ~/.cache/larp-stream.
# Run inside the test instance (Hypr-Test), as the normal user:
#   bash tools/wsl-gpu/build.sh
# Needs: gcc pkg-config wayland-scanner libwayland-dev libxkbcommon-dev liblz4-dev libgbm-dev wayland-protocols curl
#   sudo apt install gcc pkg-config libwayland-bin libwayland-dev libxkbcommon-dev liblz4-dev libgbm-dev wayland-protocols curl
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$HOME/.cache/larp-stream"
mkdir -p "$out"
cd "$out"

# Protocol files, pinned to known revisions.
WLR=https://gitlab.freedesktop.org/wlroots/wlr-protocols/-/raw/1106a4a1c57562ddd438c547da4c0d6dc150d624/unstable
VKB=https://gitlab.freedesktop.org/wlroots/wlroots/-/raw/0.18.2/protocol/virtual-keyboard-unstable-v1.xml
fetch() { [ -s "$2" ] || curl -fsSL -o "$2" "$1"; }
fetch "$WLR/wlr-screencopy-unstable-v1.xml" wlr-screencopy-unstable-v1.xml
fetch "$WLR/wlr-virtual-pointer-unstable-v1.xml" wlr-virtual-pointer-unstable-v1.xml
fetch "$VKB" virtual-keyboard-unstable-v1.xml

# linux-dmabuf comes with the wayland-protocols package.
WP="$(pkg-config --variable=pkgdatadir wayland-protocols)"
cp -f "$WP/unstable/linux-dmabuf/linux-dmabuf-unstable-v1.xml" .

srcs=()
for p in wlr-screencopy-unstable-v1 wlr-virtual-pointer-unstable-v1 virtual-keyboard-unstable-v1 \
         linux-dmabuf-unstable-v1; do
  wayland-scanner client-header "$p.xml" "$p-client-protocol.h"
  wayland-scanner private-code "$p.xml" "$p-protocol.c"
  srcs+=("$p-protocol.c")
done

# shellcheck disable=SC2046
gcc -std=gnu11 -O2 -Wall -Wno-unused-parameter -I. -o larp-stream "$here/larp-stream.c" "${srcs[@]}" \
  $(pkg-config --cflags --libs wayland-client xkbcommon liblz4 gbm) -lpthread
gcc -shared -fPIC -O2 -o dxg-dmabuf-shim.so "$here/dxg-dmabuf-shim.c" -ldl
echo "built $out/larp-stream and $out/dxg-dmabuf-shim.so"

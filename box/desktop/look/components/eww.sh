#!/usr/bin/env bash
# shellcheck shell=bash
# Component eww — widgets (bars, dashboards…) — https://github.com/elkowar/eww (MIT)
# Not in Arch's official repositories (AUR only): built here from a pinned release with Arch's own
# Rust, Wayland only, installed in ~/.local/bin/eww. Configuration: the rice's assets/eww/ (linked
# as ~/.config/eww); the windows of [eww] open start with the desktop.
EWW_VERSION="v0.6.0"

component_install() {
  if [ -x "$BIN/eww" ] && [ "$(cat "$STATE/eww.version" 2>/dev/null)" = "$EWW_VERSION-wayland" ]; then return 0; fi
  say "Building eww $EWW_VERSION (first time only, about 5 minutes)"
  pacman_install rust gtk3 gtk-layer-shell libdbusmenu-gtk3 git >/dev/null || { warn "eww: build dependencies failed."; return 1; }
  local tmp; tmp=$(mktemp -d)
  # its Cargo.lock pins time 0.3.34, which Rust 1.80 and newer refuse to compile
  if git -c advice.detachedHead=false clone -q --depth 1 -b "$EWW_VERSION" https://github.com/elkowar/eww.git "$tmp/eww" \
     && (cd "$tmp/eww" && cargo update -q -p time@0.3.34 --precise 0.3.55) \
     && (cd "$tmp/eww" && set -o pipefail && cargo build --release --no-default-features --features wayland 2>&1 | tail -3) \
     && install -m 755 "$tmp/eww/target/release/eww" "$BIN/eww"; then
    echo "$EWW_VERSION-wayland" > "$STATE/eww.version"; say "eww installed"
  else
    warn "eww build failed (see above)."
  fi
  rm -rf "$tmp"
  [ -x "$BIN/eww" ]
}
component_setup() { link_config eww "$1"; }

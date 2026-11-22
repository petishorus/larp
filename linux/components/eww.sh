#!/usr/bin/env bash
# shellcheck shell=bash
# Component eww — widgets (bars, dashboards…) — https://github.com/elkowar/eww (MIT)
# Not packaged by Ubuntu: built from a pinned release, X11 only, installed in ~/.local/bin/eww.
# The build tools (Rust, -dev packages) are removed afterwards.
EWW_VERSION="v0.6.0"

component_install() {
  if [ -x "$BIN/eww" ] && [ "$(cat "$STATE/eww.version" 2>/dev/null)" = "$EWW_VERSION" ]; then return 0; fi
  say "Building eww $EWW_VERSION (first time only, about 5 minutes)"
  local dev="build-essential pkg-config libgtk-3-dev libpango1.0-dev libcairo2-dev libglib2.0-dev libgdk-pixbuf-2.0-dev libdbusmenu-gtk3-dev"
  local p missing=""   # only the packages added here are removed afterwards
  for p in $dev; do dpkg -s "$p" >/dev/null 2>&1 || missing="$missing $p"; done
  # shellcheck disable=SC2086
  [ -z "$missing" ] || apt_install --no-install-recommends $missing >/dev/null || { warn "eww: build dependencies failed."; return 1; }
  local tmp rust_added=0; tmp=$(mktemp -d)
  if ! command -v cargo >/dev/null && [ ! -x "$HOME/.cargo/bin/cargo" ]; then
    curl -fsSL https://sh.rustup.rs -o "$tmp/rustup.sh" && sh "$tmp/rustup.sh" -y --profile minimal --no-modify-path >/dev/null \
      || { warn "eww: Rust install failed."; rm -rf "$tmp"; return 1; }
    rust_added=1
  fi
  export PATH="$HOME/.cargo/bin:$PATH"
  if git -c advice.detachedHead=false clone -q --depth 1 -b "$EWW_VERSION" https://github.com/elkowar/eww.git "$tmp/eww" \
     && (cd "$tmp/eww" && cargo build --release --no-default-features --features x11 2>&1 | tail -3) \
     && install -m 755 "$tmp/eww/target/release/eww" "$BIN/eww"; then
    echo "$EWW_VERSION" > "$STATE/eww.version"; say "eww installed"
  else
    warn "eww build failed (see above)."
  fi
  rm -rf "$tmp"
  [ "$rust_added" = 1 ] && rustup self uninstall -y >/dev/null 2>&1
  # shellcheck disable=SC2086
  [ -z "$missing" ] || sudo DEBIAN_FRONTEND=noninteractive apt-get purge -y $missing >/dev/null 2>&1
  [ -z "$missing" ] || sudo DEBIAN_FRONTEND=noninteractive apt-get autoremove --purge -y >/dev/null 2>&1
  [ -x "$BIN/eww" ]
}

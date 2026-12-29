#!/usr/bin/env bash
# =============================================================================
#  Nakaniwa — naka-plugins: Hyprland plugins of the protected base (every rice)
#    naka-plugins build     build them for the installed Hyprland (setup, after a Hyprland update)
#    naka-plugins load      load them into the running Hyprland, then reload its config (at start)
#    naka-plugins status    what is built, for which Hyprland, and what is loaded
#    naka-plugins current   true when the title bars are built for this Hyprland and Nakaniwa's fixes
#  hyprbars: the title bars of the windows (hide, maximize, close; drag to move; double-click to
#  maximize). Built from the official source (hyprwm/hyprland-plugins) against the Hyprland of Arch:
#  hyprpm does not work here. A plugin only works with the Hyprland it was built for, so "load"
#  rebuilds it first when Hyprland was updated. Settings: the protected base (hyprland.lua).
# =============================================================================
set -u
# French or English, as Settings › Region & Language (LANG): t "English" "Français"
case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in fr*) FR=1 ;; *) FR="" ;; esac
t() { if [ -n "$FR" ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
LIB="$HOME/.local/lib/nakaniwa"
SRC="${XDG_CACHE_HOME:-$HOME/.cache}/nakaniwa/hyprland-plugins"
LOG="${XDG_CACHE_HOME:-$HOME/.cache}/nakaniwa/plugins.log"
mkdir -p "$LIB" "${LOG%/*}"

installed() { pacman -Q hyprland 2>/dev/null | awk '{ sub(/-[0-9]+$/, "", $2); print $2 }'; }   # 0.57.2
built_for() { cat "$LIB/hyprbars.version" 2>/dev/null; }
# Nakaniwa's own fixes to the hyprbars source (patch_src): a new number rebuilds the title bars
PATCH=1
wanted() { echo "$(installed)+nakaniwa$PATCH"; }

patch_src() { # fixes of hyprland-plugins' main, missing from the v0.57.0 tag (no-ops on a newer source)
  local f="$SRC/hyprbars/barDeco.cpp"
  [ -f "$f" ] || return 0
  # 1. A window hidden from its own button lost the focus before the release: the release was
  #    left to the app, and the bar stayed armed, so it swallowed the release of a later click in
  #    that window (the app saw the button held down: a stuck selection or drag).
  sed -i '/^void CHyprBar::handleUpEvent/,/^}/{/m_pWindow.lock() != Desktop::focusState()->window()/{N;d}}' "$f"
  # 2. The focused window's bar under another window took the presses meant for that window.
  sed -i 's/if (WINDOWATCURSOR != m_pWindow && m_pWindow != window)$/if (WINDOWATCURSOR != m_pWindow \&\& (m_pWindow != window || WINDOWATCURSOR))/' "$f"
}

hypr() { # the running Hyprland of this user (also from SSH)
  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  local sig
  for sig in $(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null); do
    HYPRLAND_INSTANCE_SIGNATURE=$sig hyprctl version >/dev/null 2>&1 && { export HYPRLAND_INSTANCE_SIGNATURE=$sig; return 0; }
  done
  return 1
}

build() {
  local ver t ok="" so
  ver=$(installed); [ -n "$ver" ] || { echo "naka-plugins: Hyprland is not installed" >&2; return 1; }
  for t in git make g++ pkg-config; do
    command -v "$t" >/dev/null || { echo "naka-plugins: $t is missing (sudo pacman -S git make gcc pkgconf)" >&2; return 1; }
  done
  : > "$LOG"
  # The plugins of the same Hyprland version, else of its x.y.0, else the newest
  for t in "v$ver" "v${ver%.*}.0" main; do
    rm -rf "$SRC"
    git clone -q --depth 1 -b "$t" https://github.com/hyprwm/hyprland-plugins "$SRC" >>"$LOG" 2>&1 || continue
    echo "== source $t" >>"$LOG"
    patch_src
    if (cd "$SRC/hyprbars" && make all) >>"$LOG" 2>&1 && so=$(find "$SRC/hyprbars" -name '*.so' | head -n 1) && [ -n "$so" ]; then
      install -m 644 "$so" "$LIB/hyprbars.so.new" && mv "$LIB/hyprbars.so.new" "$LIB/hyprbars.so"
      wanted > "$LIB/hyprbars.version"; echo "$t" > "$LIB/hyprbars.source"
      ok=1; break
    fi
  done
  rm -rf "$SRC"
  [ -n "$ok" ] || { echo "naka-plugins: hyprbars could not be built (see $LOG)" >&2; return 1; }
  echo "hyprbars built for Hyprland $ver (source $(cat "$LIB/hyprbars.source"))"
}

load() {
  hypr || { echo "naka-plugins: Hyprland is not running" >&2; return 1; }
  if [ ! -f "$LIB/hyprbars.so" ] || [ "$(built_for)" != "$(wanted)" ]; then
    # Hyprland was updated (or the plugin never built): an old build could crash it
    notify-send -a Nakaniwa "$(t "Title bars" "Barres de titre")" "$(t "Hyprland was updated: preparing the title bars (about 20 s)…" "Hyprland a été mis à jour : préparation des barres de titre (environ 20 s)…")" 2>/dev/null
    build >/dev/null || { notify-send -a Nakaniwa "$(t "Title bars" "Barres de titre")" "$(t "They could not be built: naka-plugins build" "Elles n'ont pas pu être construites : naka-plugins build")" 2>/dev/null; return 1; }
  fi
  hyprctl plugin list 2>/dev/null | grep -qi hyprbars && return 0
  hyprctl plugin load "$LIB/hyprbars.so" >/dev/null 2>&1
  hyprctl plugin list 2>/dev/null | grep -qi hyprbars || { echo "naka-plugins: hyprbars did not load" >&2; return 1; }
  hyprctl reload >/dev/null 2>&1   # the base sets the bars up when hl.plugin.hyprbars exists
}

case "${1:-}" in
  build) build ;;
  load) load ;;
  current) [ -f "$LIB/hyprbars.so" ] && [ "$(built_for)" = "$(wanted)" ] ;;   # setup-wsl.sh: nothing to build
  status)
    echo "Hyprland installed: $(installed)"
    echo "hyprbars: $([ -f "$LIB/hyprbars.so" ] && echo "built for $(built_for) (source $(cat "$LIB/hyprbars.source" 2>/dev/null))" || echo "not built")"
    hypr && echo "loaded: $(hyprctl plugin list 2>/dev/null | grep -qi hyprbars && echo yes || echo no)" ;;
  *) sed -n '3,11p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac

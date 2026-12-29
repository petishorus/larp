#!/usr/bin/env bash
# shellcheck shell=bash
# =============================================================================
#  Nakaniwa — box/desktop/look/look.sh: the Box's look engine (decision 0017, step 4)
#  Applies a look folder (rice.toml + assets/ + apply.sh): the default look "Jade & Tide"
#  (box/desktop/base, through naka-look) without any extension, and every rice of the Ricing
#  extension (`rice apply`, which sources this file through extensions/ricing/lib.sh). Also the
#  helpers a look's apply.sh may use. The protected base (~/.config/hypr/hyprland.lua, from
#  box/desktop/hyprland.lua) loads what is written here: ~/.config/nakaniwa/full/{rice.lua,
#  settings.lua}; the look's programs (bar, wallpaper, notifications…) are started by naka-session
#  from session.list. See decisions 0013 and 0017.
# =============================================================================

NAKA_ROOT="${NAKA_ROOT:-$HOME/.local/share/nakaniwa}"
export WSLD_ROOT="$NAKA_ROOT"   # its name before 3.0.0, for the apply.sh of older rices (decision 0024)
LOOK="$NAKA_ROOT/box/desktop/look"
LOOKKIT="$LOOK/lookkit.py"                            # rice.toml -> settings (the Box's own)
RICEKIT="$NAKA_ROOT/extensions/ricing/ricekit.py"     # [[download]] only (the Ricing extension)
CFG="$HOME/.config"
BIN="$HOME/.local/bin"
STATE="$CFG/nakaniwa"
FULL="$STATE/full"
MANIFEST="$STATE/managed.list"
CACHE="$HOME/.cache/nakaniwa"
mkdir -p "$BIN" "$STATE" "$FULL" "$CACHE" "$CFG/gtk-3.0" "$CFG/gtk-4.0"
touch "$MANIFEST"

say()  { printf '\n\033[1;32m[+] %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[!] %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31m[x] %s\033[0m\n' "$*" >&2; exit 1; }

# The Hyprland session of this user, also from an SSH terminal (one desktop in the VM).
hypr_env() {
  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  # Found from outside the desktop (a wsl.exe shell): say so to naka-session, which must then have
  # Hyprland start the look's programs, with Hyprland's environment (QT_QPA_PLATFORMTHEME…)
  [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] || export NAKA_OUTSIDE=1
  local sig="" s
  for sig in $(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null); do   # old folders stay after a restart
    HYPRLAND_INSTANCE_SIGNATURE=$sig hyprctl version >/dev/null 2>&1 && break
    sig=""
  done
  [ -n "$sig" ] || return 1
  export HYPRLAND_INSTANCE_SIGNATURE="$sig"
  # Hyprland's own socket: in a shell opened by wsl.exe, WAYLAND_DISPLAY is WSLg's wayland-0,
  # where the bar, mako and swaybg cannot start (no layer shell)
  s=$(hyprctl instances -j 2>/dev/null | jq -r --arg s "$sig" '.[] | select(.instance == $s) | .wl_socket' 2>/dev/null)
  if [ -n "$s" ]; then export WAYLAND_DISPLAY="$s"
  elif [ -z "${WAYLAND_DISPLAY:-}" ]; then
    for s in "$XDG_RUNTIME_DIR"/wayland-*; do
      case "$s" in *.lock) ;; *) [ -S "$s" ] && { export WAYLAND_DISPLAY="${s##*/}"; break; } ;; esac
    done
  fi
  hyprctl version >/dev/null 2>&1
}
in_desktop() { hypr_env; }

pacman_install() { sudo pacman -S --needed --noconfirm "$@"; }
# rice_packages <name>…: the packages of a rice. pacman refuses them all for one name it does not
# know: those are left out and told, the others are installed. Fails if one is missing in the end.
rice_packages() {
  local p known=() left=()
  pacman -T -- "$@" >/dev/null 2>&1 && return 0      # all there already: at once
  if pacman -Spdd --print-format %n -- "$@" >/dev/null 2>&1; then known=("$@")
  else
    for p in "$@"; do      # which ones? (half a second each)
      if pacman -Spdd --print-format %n -- "$p" >/dev/null 2>&1; then known+=("$p"); else left+=("$p"); fi
    done
  fi
  [ ${#left[@]} = 0 ] || warn "Not in Arch's official repositories, not installed: ${left[*]}  (pacman -Ss <word> finds the right name)"
  [ ${#known[@]} = 0 ] || pacman_install "${known[@]}" || { left+=(x); warn "Not installed, pacman failed (see above): ${known[*]}"; }
  [ ${#left[@]} = 0 ]
}

# Files a rice creates outside the rice folder: removed when another rice is applied.
managed() { local p; for p in "$@"; do grep -qxF "$p" "$MANIFEST" || echo "$p" >> "$MANIFEST"; done; }
clean_managed() {
  local p; while IFS= read -r p; do [ -n "$p" ] && rm -rf -- "$p"; done < "$MANIFEST"
  : > "$MANIFEST"
}

# --- What a rice (or its apply.sh) can use ---------------------------------------------------
# autostart <name> <command>: a program of the rice, started with the desktop and restarted when
# the rice changes (bar, widgets, notifications…).
autostart() { printf '%s\t%s\n' "$1" "$2" >> "$FULL/session.list"; }

# set_wallpaper <image|folder> [minutes]: wallpaper (a folder rotates every <minutes>, 0 = never).
set_wallpaper() { printf 'WP=%q\nCYCLE=%q\n' "$1" "${2:-0}" > "$FULL/wallpaper.conf"; }

# shell_rc <<'EOF' … EOF: prompt and aliases of the terminal (sourced by ~/.bashrc).
shell_rc() { cat > "$STATE/shell.sh"; managed "$STATE/shell.sh"; }

# link_config <component> <rice dir> [name in ~/.config]: the component reads its configuration
# straight from the rice folder (live edits with rice dev).
link_config() {
  local src="$2/assets/$1" dst="$CFG/${3:-$1}"
  [ -d "$src" ] || return 0
  if [ -e "$dst" ] && [ ! -L "$dst" ]; then
    rm -rf "$dst.naka-old"; mv "$dst" "$dst.naka-old"
    warn "$dst was yours: kept as $dst.naka-old"
  fi
  ln -sfn "$(cd "$src" && pwd)" "$dst"; managed "$dst"
}

# rice_fonts <folder>…: the fonts of a rice (assets/fonts, its downloads too) for every program, as
# long as the rice is on.
rice_fonts() {
  local dst="$HOME/.local/share/fonts/naka-rice" d had=0
  [ -d "$dst" ] && had=1
  rm -rf "$dst"
  for d in "$@"; do
    [ -d "$d" ] || continue
    find "$d" -type f \( -iname '*.ttf' -o -iname '*.otf' -o -iname '*.ttc' \) -print0 |
      while IFS= read -r -d '' f; do mkdir -p "$dst"; cp -f -- "$f" "$dst/"; done
  done
  [ -d "$dst" ] && managed "$dst"
  if [ -d "$dst" ] || [ $had = 1 ]; then fc-cache "$HOME/.local/share/fonts" >/dev/null 2>&1 || true; fi
}

# gtk_settings <gtk theme> <icons> <cursor> <font> <mono font>: look of GTK apps (empty = keep).
gtk_settings() {
  local gtk="$1" icons="$2" cursor="$3" font="$4" mono="$5" f
  if command -v gsettings >/dev/null; then
    [ -n "$gtk" ] && gsettings set org.gnome.desktop.interface gtk-theme "$gtk" 2>/dev/null
    [ -n "$icons" ] && gsettings set org.gnome.desktop.interface icon-theme "$icons" 2>/dev/null
    [ -n "$cursor" ] && gsettings set org.gnome.desktop.interface cursor-theme "$cursor" 2>/dev/null
    [ -n "$font" ] && gsettings set org.gnome.desktop.interface font-name "$font" 2>/dev/null
    [ -n "$mono" ] && gsettings set org.gnome.desktop.interface monospace-font-name "$mono" 2>/dev/null
    gsettings set org.gnome.desktop.interface color-scheme prefer-dark 2>/dev/null
    gsettings set org.gnome.desktop.wm.preferences button-layout 'appmenu:' 2>/dev/null   # buttons: Nakaniwa's title bars
  fi
  for f in "$CFG/gtk-3.0/settings.ini" "$CFG/gtk-4.0/settings.ini"; do
    {
      echo "[Settings]"
      [ -n "$gtk" ] && echo "gtk-theme-name=$gtk"
      [ -n "$icons" ] && echo "gtk-icon-theme-name=$icons"
      [ -n "$cursor" ] && echo "gtk-cursor-theme-name=$cursor"
      [ -n "$font" ] && echo "gtk-font-name=$font"
      echo "gtk-application-prefer-dark-theme=1"
      echo "gtk-decoration-layout=menu:"   # no buttons in the apps: Nakaniwa's title bars have them
    } > "$f"
  done
  if [ -n "$cursor" ]; then
    printf '%s\n' "$cursor" > "$FULL/cursor"
    hyprctl setcursor "$cursor" 24 >/dev/null 2>&1 || true
  fi
}

# --- rice apply ------------------------------------------------------------------------------
rice_begin() {
  [ "$(id -u)" -ne 0 ] || die "Run it as your normal user (not root)."
  say "Applying the look '$1'"
  clean_managed
  : > "$FULL/session.list"
  rm -f "$FULL/wallpaper.conf" "$FULL/cursor" "$STATE/shell.sh"
  echo "$1" > "$STATE/current"
}

rice_end() {
  if hypr_env; then
    say "Reloading the desktop"
    hyprctl reload >/dev/null 2>&1 || true
    bash "$NAKA_ROOT/box/desktop/session.sh" restart
    pkill -USR1 -x kitty 2>/dev/null || true          # kitty rereads its config
    pkill -USR2 -x ghostty 2>/dev/null || true        # ghostty too
    if [ -s "$FULL/frame.conf" ] && [ -x "$BIN/naka-bridge" ]; then
      # shellcheck disable=SC2046
      "$BIN/naka-bridge" notify frame $(cat "$FULL/frame.conf") >/dev/null 2>&1 || true
    fi
    say "Look '$(cat "$STATE/current")' applied."
  else
    say "Look '$(cat "$STATE/current")' saved: it shows when the desktop starts."
  fi
}

apply_full() {
  local d="$1" R_ID R_NAME R_GTK R_ICONS R_CURSOR R_FONT R_MONO R_TITLE_FONT R_WORKSPACES R_BUTTONS \
        R_WALLPAPER R_WP_INTERVAL R_HAS_DOWNLOADS R_EWW_OPEN R_ENGINE R_APT R_REQUIRES R_PACMAN c
  eval "$(python3 "$LOOKKIT" env "$d")" || die "rice.toml could not be read (run: rice check $d)"
  [ "$R_ENGINE" = full ] || die "'$R_ID' is an old LARP Lite rice (set aside): Nakaniwa rices have engine = \"full\"."
  rice_begin "$R_ID"
  local RD="$STATE/rice-data/$R_ID"          # assets and downloads, removed on the next rice
  rm -rf "$RD"; mkdir -p "$RD"; managed "$RD"
  [ -d "$d/assets" ] && cp -r "$d/assets" "$RD/"
  if [ ${#R_PACMAN[@]} -gt 0 ]; then
    say "Packages: ${R_PACMAN[*]}"
    rice_packages "${R_PACMAN[@]}" || true      # the rice is applied without them, and says so
  fi
  for c in "${R_REQUIRES[@]}"; do
    say "Component: $c"
    # shellcheck disable=SC1090
    if . "$LOOK/components/$c.sh" && component_install; then
      component_setup "$d"
    else
      warn "Component $c could not be installed."
    fi
  done
  if [ -n "$R_HAS_DOWNLOADS" ]; then   # rices only: the default look downloads nothing
    say "Downloads"
    [ -f "$RICEKIT" ] || die "'$R_ID' downloads files: that needs the Ricing extension."
    python3 "$RICEKIT" fetch "$d" "$RD" || die "Download failed."
  fi
  rice_fonts "$RD/assets/fonts"
  if [ -n "$R_GTK$R_ICONS$R_CURSOR$R_FONT$R_MONO" ]; then
    say "Theme"; gtk_settings "$R_GTK" "$R_ICONS" "$R_CURSOR" "$R_FONT" "$R_MONO"
  fi
  if [ -n "$R_WALLPAPER" ]; then
    local wp="$d/$R_WALLPAPER"; [ -e "$wp" ] || wp="$RD/$R_WALLPAPER"
    set_wallpaper "$wp" "$R_WP_INTERVAL"
  fi
  python3 "$LOOKKIT" full-write "$d" "$FULL" >/dev/null || die "rice.toml could not be turned into settings (rice check $R_ID)"
  if [ -n "$R_EWW_OPEN" ]; then
    autostart eww "$BIN/eww daemon --no-daemonize & sleep 1; $BIN/eww open-many $R_EWW_OPEN; wait"
  fi
  if [ -f "$d/apply.sh" ]; then
    say "Its script (apply.sh)"
    # shellcheck disable=SC1091
    HERE="$d" RICE_DATA="$RD" . "$d/apply.sh"
  fi
  # A rice from before 3.0.0 brings larp-notify, larp-control… (record 0024): Settings and the
  # keyboard shortcuts call naka-notify
  for c in "$BIN"/larp-*; do
    [ -f "$c" ] && [ ! -L "$c" ] && grep -qxF "$c" "$MANIFEST" || continue
    c=${c##*/larp-}
    [ -e "$BIN/naka-$c" ] || { ln -sfn "larp-$c" "$BIN/naka-$c"; managed "$BIN/naka-$c"; }
  done
  # A copy of one of LARP's looks greets each terminal with LARP's own logo: with Nakaniwa's, in the
  # applied copy ($RD). The rice itself is not edited, and a logo of its author stays.
  local ff="$RD/assets/fastfetch"
  if [[ "$(sha256sum "$ff/logo.txt" 2>/dev/null)" = defaff35827e90148ae6a0cd* ]]; then
    cp "$NAKA_ROOT/box/desktop/base/assets/fastfetch/logo.txt" "$ff/logo.txt"
    sed -i 's/LA\(\\u001b\[[0-9;]*m\)RP\(\\u001b\[[0-9;]*m\)  rice playground/Naka\1niwa\2  a Linux garden/' "$ff"/*.jsonc 2>/dev/null
    [ -L "$FULL/fastfetch-logo.txt" ] && ln -sfn "$ff/logo.txt" "$FULL/fastfetch-logo.txt"
    [ -f "$STATE/shell.sh" ] && sed -i "s#^\(LARP\|NAKA\)_FASTFETCH=.*#\1_FASTFETCH=$(printf %q "$ff")#" "$STATE/shell.sh"
  fi
  rice_end
}

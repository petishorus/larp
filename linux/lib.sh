#!/usr/bin/env bash
# =============================================================================
#  LARP Lite — linux/lib.sh
#  Helpers shared by the installer, the default look and the rices.
#  A rice does:  source "$WSLD_ROOT/linux/lib.sh"; rice_begin <nom>; ...; rice_end
# =============================================================================

WSLD_ROOT="${WSLD_ROOT:-$HOME/.local/share/wsl-desktop}"
CFG="$HOME/.config"
XF="$CFG/xfce4/xfconf/xfce-perchannel-xml"
BIN="$HOME/.local/bin"
STATE="$CFG/wsl-desktop"
MANIFEST="$STATE/managed.list"
mkdir -p "$XF" "$BIN" "$STATE" "$CFG/autostart" "$CFG/gtk-3.0" "$CFG/gtk-4.0"
touch "$MANIFEST"

# Display (written by the installer from the Windows scaling)
SCALE=1; DPI=96
[ -f "$STATE/display.conf" ] && . "$STATE/display.conf"

say()  { printf '\n\033[1;32m[+] %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[!] %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31m[x] %s\033[0m\n' "$*" >&2; exit 1; }

apt_install() { sudo DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"; }

# Close the open desktop session (otherwise XFCE writes its settings back)
stop_session() {
  pkill -u "$USER" -x xfce4-session 2>/dev/null; sleep 2
  pkill -u "$USER" -x xfconfd 2>/dev/null
  pkill -u "$USER" Xorg 2>/dev/null; sleep 1
}

# --- Files managed by a rice (removed by "rice reset") ----------------
managed() { local p; for p in "$@"; do grep -qxF "$p" "$MANIFEST" || echo "$p" >> "$MANIFEST"; done; }
clean_managed() {
  local p; while IFS= read -r p; do [ -n "$p" ] && rm -rf -- "$p"; done < "$MANIFEST"
  : > "$MANIFEST"
}

# --- Configuration helpers -------------------------------------------------
theme_exists() { [ -d "$HOME/.themes/$1" ] || [ -d "/usr/share/themes/$1" ]; }

# Window border theme matching the scale (-xhdpi variants for 200%)
xfwm_theme_for() {
  local t="$1"
  if [ "$SCALE" -ge 2 ]; then
    for d in "$HOME/.themes" /usr/share/themes; do [ -d "$d/$t-xhdpi/xfwm4" ] && { echo "$t-xhdpi"; return; }; done
    echo "Default-xhdpi"
  else
    for d in "$HOME/.themes" /usr/share/themes; do [ -d "$d/$t/xfwm4" ] && { echo "$t"; return; }; done
    echo "Default"
  fi
}

# write_xsettings <GTK theme> <icons> <font> <mono font>
write_xsettings() {
  cat > "$XF/xsettings.xml" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="$1"/>
    <property name="IconThemeName" type="string" value="$2"/>
  </property>
  <property name="Gtk" type="empty">
    <property name="FontName" type="string" value="$3"/>
    <property name="MonospaceFontName" type="string" value="$4"/>
    <property name="CursorThemeSize" type="int" value="$((24 * SCALE))"/>
  </property>
  <property name="Gdk" type="empty">
    <property name="WindowScalingFactor" type="int" value="$SCALE"/>
  </property>
  <property name="Xft" type="empty">
    <property name="DPI" type="int" value="$DPI"/>
    <property name="Antialias" type="int" value="1"/>
    <property name="HintStyle" type="string" value="hintslight"/>
    <property name="RGBA" type="string" value="rgb"/>
  </property>
</channel>
EOF
  # Same theme for Linux apps opened outside the desktop (WSLg)
  for v in 3.0 4.0; do
    printf '[Settings]\ngtk-theme-name=%s\ngtk-icon-theme-name=%s\ngtk-font-name=%s\ngtk-application-prefer-dark-theme=1\n' \
      "$1" "$2" "$3" > "$CFG/gtk-$v/settings.ini"
  done
}

# write_xfwm <GTK theme> <title font> [4 workspace names] [buttons, e.g. "CHM|" macOS-style]
write_xfwm() {
  local names="${3:-1 2 3 4}" buttons="${4:-O|HMC}" vals=""
  for n in $names; do vals="$vals      <value type=\"string\" value=\"$n\"/>"$'\n'; done
  cat > "$XF/xfwm4.xml" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="theme" type="string" value="$(xfwm_theme_for "$1")"/>
    <property name="title_font" type="string" value="$2"/>
    <property name="title_alignment" type="string" value="center"/>
    <property name="button_layout" type="string" value="$buttons"/>
    <property name="use_compositing" type="bool" value="false"/>
    <property name="workspace_count" type="int" value="4"/>
    <property name="workspace_names" type="array">
$vals    </property>
    <property name="snap_to_border" type="bool" value="true"/>
    <property name="tile_on_move" type="bool" value="true"/>
  </property>
</channel>
EOF
}

# Favorites (menu): .desktop patterns -> XML, installed ones only
favorites_xml() {
  local out="" f
  for pat in "$@"; do
    f=$(ls /usr/share/applications/$pat 2>/dev/null | head -1)
    [ -n "$f" ] && out="$out        <value type=\"string\" value=\"$(basename "$f")\"/>"$'\n'
  done
  printf '%s' "$out"
}

# on_first_session <id> <script>: run the script once, the next time the desktop opens
on_first_session() {
  local id="$1" src="$2" dst="$BIN/wsld-firstrun-$1.sh" desk="$CFG/autostart/wsld-firstrun-$1.desktop"
  cp "$src" "$dst"; chmod +x "$dst"
  printf '[Desktop Entry]\nType=Application\nName=wsld-%s\nExec=sh -c "sleep 5; %s; rm -f %s"\n' "$id" "$dst" "$desk" > "$desk"
  managed "$dst" "$desk"
}

# autostart <name> <command>: run every time the desktop opens
autostart() {
  printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\n' "$1" "$2" > "$CFG/autostart/wsld-$1.desktop"
  managed "$CFG/autostart/wsld-$1.desktop"
}

# set_wallpaper <image | folder> [minutes]: wallpaper (folder = random rotation)
set_wallpaper() { printf 'WP="%s"\nCYCLE=%s\n' "$1" "${2:-0}" > "$STATE/wallpaper.conf"; }

# set_session <command>: window manager / desktop started by the rice (default: startxfce4).
# E.g. set_session i3  or  set_session bspwm. Removed by "rice reset".
set_session() { echo "$1" > "$STATE/session"; managed "$STATE/session"; }

# File sourced by ~/.bashrc (prompt, aliases…), specific to each rice
shell_rc() { cat > "$STATE/shell.sh"; managed "$STATE/shell.sh"; }

# --- Default look: clean macOS-like desktop ------------------------------------------------
# Slim top bar (menu, clock), centered dock, window buttons on the left,
# rounded corners and soft shadows, dark WhiteSur theme, LARP Lite wallpaper.
base_gtk_theme() {
  local t
  t=$(ls "$HOME/.themes" 2>/dev/null | grep -E '^WhiteSur-Dark$' | head -1)
  [ -n "$t" ] || t=$(ls "$HOME/.themes" 2>/dev/null | grep -i '^WhiteSur' | grep -i dark | grep -vi hdpi | head -1)
  if [ -z "$t" ]; then if theme_exists Greybird-dark; then t="Greybird-dark"; else t="Adwaita-dark"; fi; fi
  echo "$t"
}

apply_base() {
  rm -f "$XF"/*.xml "$CFG/xfce4/panel/"*.rc 2>/dev/null
  [ -x "$STATE/bin/papirus-folders" ] && sudo "$STATE/bin/papirus-folders" -D --theme Papirus-Dark >/dev/null 2>&1

  local gtk; gtk=$(base_gtk_theme)
  write_xsettings "$gtk" "Papirus-Dark" "Inter 10" "JetBrains Mono 10"
  write_xfwm "$gtk" "Inter Semi-Bold 9" "1 2 3 4" "CHM|"

  # Top bar: menu on the left, tray, clock and log out on the right
  cat > "$XF/xfce4-panel.xml" <<PANEL
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
  <property name="configver" type="int" value="2"/>
  <property name="panels" type="array">
    <value type="int" value="1"/>
    <property name="dark-mode" type="bool" value="true"/>
    <property name="panel-1" type="empty">
      <property name="position" type="string" value="p=6;x=0;y=0"/>
      <property name="length" type="uint" value="100"/>
      <property name="position-locked" type="bool" value="true"/>
      <property name="size" type="uint" value="26"/>
      <property name="icon-size" type="uint" value="16"/>
      <property name="background-style" type="uint" value="1"/>
      <property name="background-rgba" type="array">
        <value type="double" value="0.04"/><value type="double" value="0.06"/>
        <value type="double" value="0.16"/><value type="double" value="0.72"/>
      </property>
      <property name="plugin-ids" type="array">
        <value type="int" value="1"/><value type="int" value="2"/><value type="int" value="3"/>
        <value type="int" value="4"/><value type="int" value="5"/>
      </property>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="string" value="whiskermenu">
      <property name="button-icon" type="string" value="view-app-grid-symbolic"/>
      <property name="show-button-title" type="bool" value="false"/>
      <property name="menu-width" type="int" value="500"/>
      <property name="menu-height" type="int" value="540"/>
      <property name="menu-opacity" type="int" value="96"/>
      <property name="launcher-show-description" type="bool" value="false"/>
      <property name="category-icon-size" type="int" value="0"/>
      <property name="item-icon-size" type="int" value="1"/>
      <property name="profile-shape" type="int" value="2"/>
      <property name="position-categories-alternate" type="bool" value="true"/>
      <property name="show-command-lockscreen" type="bool" value="false"/>
      <property name="show-command-switchuser" type="bool" value="false"/>
      <property name="show-command-menueditor" type="bool" value="false"/>
      <property name="show-command-shutdown" type="bool" value="false"/>
      <property name="show-command-restart" type="bool" value="false"/>
      <property name="show-command-suspend" type="bool" value="false"/>
      <property name="show-command-hibernate" type="bool" value="false"/>
      <property name="favorites" type="array">
$(favorites_xml xfce4-terminal.desktop thunar.desktop '*mousepad.desktop' '*ristretto.desktop' '*taskmanager.desktop' xfce-settings-manager.desktop)      </property>
    </property>
    <property name="plugin-2" type="string" value="separator">
      <property name="expand" type="bool" value="true"/><property name="style" type="uint" value="0"/>
    </property>
    <property name="plugin-3" type="string" value="systray">
      <property name="square-icons" type="bool" value="true"/>
    </property>
    <property name="plugin-4" type="string" value="clock">
      <property name="mode" type="uint" value="2"/>
      <property name="digital-layout" type="uint" value="3"/>
      <property name="digital-time-format" type="string" value="%a %d %b  %H:%M"/>
    </property>
    <property name="plugin-5" type="string" value="actions">
      <property name="appearance" type="uint" value="0"/>
      <property name="items" type="array">
        <value type="string" value="-lock-screen"/><value type="string" value="-switch-user"/>
        <value type="string" value="-separator"/><value type="string" value="-suspend"/>
        <value type="string" value="-hibernate"/><value type="string" value="-hybrid-sleep"/>
        <value type="string" value="-separator"/><value type="string" value="-shutdown"/>
        <value type="string" value="-restart"/><value type="string" value="-separator"/>
        <value type="string" value="+logout"/><value type="string" value="-logout-dialog"/>
      </property>
    </property>
  </property>
</channel>
PANEL

  cat > "$XF/xfce4-terminal.xml" <<'TERM'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-terminal" version="1.0">
  <property name="font-use-system" type="bool" value="false"/>
  <property name="font-name" type="string" value="JetBrains Mono 11"/>
  <property name="color-use-theme" type="bool" value="false"/>
  <property name="color-foreground" type="string" value="#d9dee9"/>
  <property name="color-background" type="string" value="#0d1330"/>
  <property name="color-cursor" type="string" value="#d7b46a"/>
  <property name="color-palette" type="string" value="#1a2350;#e8788a;#5dbba6;#d7b46a;#4a8fe7;#9b93e8;#4cc6ee;#d9dee9;#3a4677;#f29ba8;#a6dcbc;#f2dca0;#8cc4ff;#c2bcf5;#a9f0f4;#eef3f8"/>
  <property name="background-mode" type="string" value="TERMINAL_BACKGROUND_TRANSPARENT"/>
  <property name="background-darkness" type="double" value="0.94"/>
  <property name="misc-menubar-default" type="bool" value="false"/>
  <property name="misc-cursor-shape" type="string" value="TERMINAL_CURSOR_SHAPE_IBEAM"/>
  <property name="scrolling-bar" type="string" value="TERMINAL_SCROLLBAR_NONE"/>
</channel>
TERM
  cat > "$XF/xfce4-desktop.xml" <<'DESK'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-desktop" version="1.0">
  <property name="desktop-icons" type="empty"><property name="style" type="int" value="0"/></property>
</channel>
DESK

  # Rounded, discreet menus
  cp "$WSLD_ROOT/linux/base/gtk.css" "$CFG/gtk-3.0/gtk.css"; managed "$CFG/gtk-3.0/gtk.css"

  # Effects: rounded corners, soft shadows
  mkdir -p "$CFG/picom"; cp "$WSLD_ROOT/linux/base/picom.conf" "$CFG/picom/picom.conf"; managed "$CFG/picom"
  autostart picom "picom --config $CFG/picom/picom.conf"

  # Centered dock at the bottom
  mkdir -p "$CFG/plank/dock1/launchers"; rm -f "$CFG/plank/dock1/launchers/"*.dockitem; managed "$CFG/plank"
  local f pat
  for pat in thunar.desktop xfce4-terminal.desktop '*mousepad.desktop' '*ristretto.desktop' '*taskmanager.desktop' xfce-settings-manager.desktop; do
    f=$(ls /usr/share/applications/$pat 2>/dev/null | head -1)
    if [ -n "$f" ]; then printf '[PlankDockItemPreferences]\nLauncher=file://%s\n' "$f" > "$CFG/plank/dock1/launchers/$(basename "$f" .desktop).dockitem"; fi
  done
  autostart plank 'sh -c "sleep 2; plank"'

  # Wallpaper
  mkdir -p "$CFG/wallpapers/wsl-desktop"; cp "$WSLD_ROOT/assets/wallpapers/"* "$CFG/wallpapers/wsl-desktop/"; managed "$CFG/wallpapers/wsl-desktop"
  set_wallpaper "$CFG/wallpapers/wsl-desktop/larp-jade-tide.jpg"

  # First time the desktop opens: wallpaper, dock, Alt shortcuts
  on_first_session desktop "$WSLD_ROOT/linux/base/firstrun.sh"
}

# --- Rice lifecycle ---------------------------------------------------------
# Run from a terminal INSIDE the desktop? (XRDP_SESSION is set in the session)
# Then the desktop is only closed at the end, otherwise the terminal (and the script) would die.
in_session() { [ -n "${XRDP_SESSION:-}" ]; }

rice_begin() {
  [ "$(id -u)" -ne 0 ] || die "Run it as your normal user (not root)."
  say "Applying rice '$1'"
  sudo -v || die "sudo is required."
  if in_session; then
    warn "Run from inside the desktop: it will close at the end and reopen by itself."
  else
    stop_session
  fi
  clean_managed
  apply_base
  echo "$1" > "$STATE/current"
}

rice_end() {
  say "Rice '$(cat "$STATE/current")' applied. Reopen the desktop with the LARP Lite icon."
  if in_session; then
    echo "Closing the desktop in 5 seconds… it will reopen by itself."
    touch "$STATE/reopen"   # read by the Windows launcher, which reopens the desktop
    sleep 5
    # Kill xfconfd hard: it must not write the old settings over the new ones
    pkill -KILL -u "$USER" -x xfconfd 2>/dev/null
    pkill -u "$USER" -x xfce4-session 2>/dev/null
    pkill -u "$USER" Xorg 2>/dev/null
  fi
}

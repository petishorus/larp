#!/usr/bin/env bash
# =============================================================================
#  WSL Desktop — linux/lib.sh
#  Fonctions partagées par l'installation, la base et les rices.
#  Un rice fait :  source "$WSLD_ROOT/linux/lib.sh"; rice_begin <nom>; ...; rice_end
# =============================================================================

WSLD_ROOT="${WSLD_ROOT:-$HOME/.local/share/wsl-desktop}"
CFG="$HOME/.config"
XF="$CFG/xfce4/xfconf/xfce-perchannel-xml"
BIN="$HOME/.local/bin"
STATE="$CFG/wsl-desktop"
MANIFEST="$STATE/managed.list"
mkdir -p "$XF" "$BIN" "$STATE" "$CFG/autostart" "$CFG/gtk-3.0" "$CFG/gtk-4.0"
touch "$MANIFEST"

# Affichage (écrit par l'installation à partir de la mise à l'échelle Windows)
SCALE=1; DPI=96
[ -f "$STATE/display.conf" ] && . "$STATE/display.conf"

say()  { printf '\n\033[1;32m[+] %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[!] %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31m[x] %s\033[0m\n' "$*" >&2; exit 1; }

apt_install() { sudo DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"; }

# Ferme la session bureau ouverte (XFCE réécrit ses réglages sinon)
stop_session() {
  pkill -u "$USER" -x xfce4-session 2>/dev/null; sleep 2
  pkill -u "$USER" -x xfconfd 2>/dev/null
  pkill -u "$USER" Xorg 2>/dev/null; sleep 1
}

# --- Fichiers gérés par un rice (supprimés par « rice reset ») ----------------
managed() { for p in "$@"; do grep -qxF "$p" "$MANIFEST" || echo "$p" >> "$MANIFEST"; done; }
clean_managed() {
  while IFS= read -r p; do [ -n "$p" ] && rm -rf -- "$p"; done < "$MANIFEST"
  : > "$MANIFEST"
}

# --- Briques de configuration -------------------------------------------------
theme_exists() { [ -d "$HOME/.themes/$1" ] || [ -d "/usr/share/themes/$1" ]; }

# Thème de bordures de fenêtres adapté à l'échelle (variantes -xhdpi pour 200 %)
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

# write_xsettings <thème GTK> <icônes> <police> <police mono>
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
  # Même thème pour les applis Linux ouvertes hors bureau (WSLg)
  for v in 3.0 4.0; do
    printf '[Settings]\ngtk-theme-name=%s\ngtk-icon-theme-name=%s\ngtk-font-name=%s\ngtk-application-prefer-dark-theme=1\n' \
      "$1" "$2" "$3" > "$CFG/gtk-$v/settings.ini"
  done
}

# write_xfwm <thème GTK> <police des titres> [noms des 4 espaces] [boutons, ex. "CHM|" façon macOS]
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

# Favoris (menu) : liste de motifs .desktop -> XML, uniquement ceux installés
favorites_xml() {
  local out="" f
  for pat in "$@"; do
    f=$(ls /usr/share/applications/$pat 2>/dev/null | head -1)
    [ -n "$f" ] && out="$out        <value type=\"string\" value=\"$(basename "$f")\"/>"$'\n'
  done
  printf '%s' "$out"
}

# on_first_session <id> <script> : exécute le script une fois, à la prochaine ouverture du bureau
on_first_session() {
  local id="$1" src="$2" dst="$BIN/wsld-firstrun-$1.sh" desk="$CFG/autostart/wsld-firstrun-$1.desktop"
  cp "$src" "$dst"; chmod +x "$dst"
  printf '[Desktop Entry]\nType=Application\nName=wsld-%s\nExec=sh -c "sleep 5; %s; rm -f %s"\n' "$id" "$dst" "$desk" > "$desk"
  managed "$dst" "$desk"
}

# autostart <nom> <commande> : lancé à chaque ouverture du bureau
autostart() {
  printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\n' "$1" "$2" > "$CFG/autostart/wsld-$1.desktop"
  managed "$CFG/autostart/wsld-$1.desktop"
}

# set_wallpaper <image | dossier> [minutes] : fond d'écran (dossier = rotation aléatoire)
set_wallpaper() { printf 'WP="%s"\nCYCLE=%s\n' "$1" "${2:-0}" > "$STATE/wallpaper.conf"; }

# set_session <commande> : gestionnaire de fenêtres / bureau lancé par le rice (défaut : startxfce4).
# Ex. : set_session i3   ou   set_session bspwm. Retiré par « rice reset ».
set_session() { echo "$1" > "$STATE/session"; managed "$STATE/session"; }

# Fichier sourcé par ~/.bashrc (prompt, alias…) — propre à chaque rice
shell_rc() { cat > "$STATE/shell.sh"; managed "$STATE/shell.sh"; }

# --- Base : bureau épuré façon macOS ------------------------------------------------
# Barre fine en haut (menu, horloge), dock centré en bas, boutons de fenêtre à gauche,
# coins arrondis et ombres douces, thème WhiteSur sombre, fond d'écran WSL Desktop.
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

  # Barre du haut : menu à gauche, zone de notification, horloge et déconnexion à droite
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
        <value type="double" value="0.08"/><value type="double" value="0.08"/>
        <value type="double" value="0.10"/><value type="double" value="0.72"/>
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
  <property name="color-foreground" type="string" value="#e6e6ef"/>
  <property name="color-background" type="string" value="#16161e"/>
  <property name="color-cursor" type="string" value="#a9b1ff"/>
  <property name="color-palette" type="string" value="#2a2a37;#ff6b81;#7ee0a1;#ffd479;#7aa2f7;#c3a6ff;#7dd3e8;#d6d6e0;#4a4a5a;#ff8fa1;#9cf0bb;#ffe199;#9bb8ff;#d6c2ff;#9fe3f0;#ffffff"/>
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

  # Menus arrondis et discrets
  cp "$WSLD_ROOT/linux/base/gtk.css" "$CFG/gtk-3.0/gtk.css"; managed "$CFG/gtk-3.0/gtk.css"

  # Effets : coins arrondis, ombres douces
  mkdir -p "$CFG/picom"; cp "$WSLD_ROOT/linux/base/picom.conf" "$CFG/picom/picom.conf"; managed "$CFG/picom"
  autostart picom "picom --config $CFG/picom/picom.conf"

  # Dock centré en bas
  mkdir -p "$CFG/plank/dock1/launchers"; rm -f "$CFG/plank/dock1/launchers/"*.dockitem; managed "$CFG/plank"
  local f pat
  for pat in thunar.desktop xfce4-terminal.desktop '*mousepad.desktop' '*ristretto.desktop' '*taskmanager.desktop' xfce-settings-manager.desktop; do
    f=$(ls /usr/share/applications/$pat 2>/dev/null | head -1)
    if [ -n "$f" ]; then printf '[PlankDockItemPreferences]\nLauncher=file://%s\n' "$f" > "$CFG/plank/dock1/launchers/$(basename "$f" .desktop).dockitem"; fi
  done
  autostart plank 'sh -c "sleep 2; plank"'

  # Fond d'écran
  mkdir -p "$CFG/wallpapers/wsl-desktop"; cp "$WSLD_ROOT/assets/wallpapers/"* "$CFG/wallpapers/wsl-desktop/"; managed "$CFG/wallpapers/wsl-desktop"
  set_wallpaper "$CFG/wallpapers/wsl-desktop/wsl-dark.jpg"

  # À la 1re ouverture du bureau : fond d'écran, dock, raccourcis en Alt
  on_first_session desktop "$WSLD_ROOT/linux/base/firstrun.sh"
}

# --- Cycle de vie d'un rice ---------------------------------------------------------
# Lancé depuis un terminal DU bureau ? (XRDP_SESSION est défini dans la session)
# Dans ce cas on ne ferme le bureau qu'à la fin, sinon le terminal — et le script — mourraient.
in_session() { [ -n "${XRDP_SESSION:-}" ]; }

rice_begin() {
  [ "$(id -u)" -ne 0 ] || die "Lance-le avec ton utilisateur normal (pas root)."
  say "Application du rice « $1 »"
  sudo -v || die "sudo est nécessaire."
  if in_session; then
    warn "Lancé depuis le bureau : il se fermera à la fin, rouvre-le ensuite avec l'icône WSL Desktop."
  else
    stop_session
  fi
  clean_managed
  apply_base
  echo "$1" > "$STATE/current"
}

rice_end() {
  say "Rice « $(cat "$STATE/current") » appliqué. Rouvre le bureau avec l'icône WSL Desktop."
  if in_session; then
    echo "Fermeture du bureau dans 5 secondes… il se rouvrira tout seul."
    touch "$STATE/reopen"   # lu par le lanceur Windows, qui rouvre le bureau
    sleep 5
    # xfconfd tué net : il ne doit pas réécrire les anciens réglages par-dessus les nouveaux
    pkill -KILL -u "$USER" -x xfconfd 2>/dev/null
    pkill -u "$USER" -x xfce4-session 2>/dev/null
    pkill -u "$USER" Xorg 2>/dev/null
  fi
}

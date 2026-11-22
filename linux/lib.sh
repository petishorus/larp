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

# write_xfwm <thème GTK> <police des titres> [noms des 4 espaces séparés par des espaces]
write_xfwm() {
  local names="${3:-1 2 3 4}" vals=""
  for n in $names; do vals="$vals      <value type=\"string\" value=\"$n\"/>"$'\n'; done
  cat > "$XF/xfwm4.xml" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="theme" type="string" value="$(xfwm_theme_for "$1")"/>
    <property name="title_font" type="string" value="$2"/>
    <property name="title_alignment" type="string" value="center"/>
    <property name="button_layout" type="string" value="O|HMC"/>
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

# Fichier sourcé par ~/.bashrc (prompt, alias…) — propre à chaque rice
shell_rc() { cat > "$STATE/shell.sh"; managed "$STATE/shell.sh"; }

# --- Base : bureau XFCE simple et neutre -----------------------------------------
apply_base() {
  rm -f "$XF"/*.xml "$CFG/xfce4/panel/"*.rc 2>/dev/null
  [ -x "$STATE/bin/papirus-folders" ] && sudo "$STATE/bin/papirus-folders" -D --theme Papirus-Dark >/dev/null 2>&1

  local gtk="Adwaita-dark"; theme_exists Greybird-dark && gtk="Greybird-dark"
  write_xsettings "$gtk" "Papirus-Dark" "Inter 10" "JetBrains Mono 10"
  write_xfwm "$gtk" "Inter Bold 9"

  cat > "$XF/xfce4-panel.xml" <<EOF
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
      <property name="size" type="uint" value="30"/>
      <property name="icon-size" type="uint" value="16"/>
      <property name="plugin-ids" type="array">
        <value type="int" value="1"/><value type="int" value="2"/><value type="int" value="3"/>
        <value type="int" value="4"/><value type="int" value="5"/><value type="int" value="6"/>
      </property>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="string" value="whiskermenu">
      <property name="show-button-title" type="bool" value="false"/>
      <property name="launcher-show-description" type="bool" value="false"/>
      <property name="show-command-lockscreen" type="bool" value="false"/>
      <property name="show-command-switchuser" type="bool" value="false"/>
      <property name="favorites" type="array">
$(favorites_xml xfce4-terminal.desktop thunar.desktop '*mousepad.desktop' '*taskmanager.desktop' xfce-settings-manager.desktop)      </property>
    </property>
    <property name="plugin-2" type="string" value="tasklist">
      <property name="flat-buttons" type="bool" value="true"/>
      <property name="show-handle" type="bool" value="false"/>
    </property>
    <property name="plugin-3" type="string" value="separator">
      <property name="expand" type="bool" value="true"/><property name="style" type="uint" value="0"/>
    </property>
    <property name="plugin-4" type="string" value="systray"/>
    <property name="plugin-5" type="string" value="clock">
      <property name="mode" type="uint" value="2"/>
    </property>
    <property name="plugin-6" type="string" value="actions"/>
  </property>
</channel>
EOF

  cat > "$XF/xfce4-terminal.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-terminal" version="1.0">
  <property name="font-use-system" type="bool" value="false"/>
  <property name="font-name" type="string" value="JetBrains Mono 11"/>
  <property name="misc-menubar-default" type="bool" value="false"/>
  <property name="scrolling-bar" type="string" value="TERMINAL_SCROLLBAR_NONE"/>
</channel>
EOF

  # Raccourcis en Alt (la touche Windows reste à Windows en mode fenêtre)
  local fr; fr=$(mktemp)
  cat > "$fr" <<'EOF'
#!/usr/bin/env bash
K=xfce4-keyboard-shortcuts
xfconf-query -c $K -p '/commands/custom/<Alt>Return' -n -t string -s 'xfce4-terminal'
xfconf-query -c $K -p '/commands/custom/<Alt>space'  -n -t string -s 'xfce4-popup-whiskermenu'
xfconf-query -c $K -p '/commands/custom/<Alt>e'      -n -t string -s 'thunar'
EOF
  on_first_session shortcuts "$fr"; rm -f "$fr"
}

# --- Cycle de vie d'un rice ---------------------------------------------------------
rice_begin() {
  [ "$(id -u)" -ne 0 ] || die "Lance-le avec ton utilisateur normal (pas root)."
  say "Application du rice « $1 »"
  sudo -v || die "sudo est nécessaire."
  stop_session
  clean_managed
  apply_base
  echo "$1" > "$STATE/current"
}

rice_end() {
  say "Rice « $(cat "$STATE/current") » appliqué. Rouvre le bureau avec l'icône WSL Desktop."
}

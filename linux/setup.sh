#!/usr/bin/env bash
# =============================================================================
#  WSL Cyber Desktop — linux/setup.sh
#  Installe et configure le bureau XFCE "hacker / cyber" dans Ubuntu 24.04 (WSL),
#  accessible depuis Windows en Bureau à distance (localhost:3390).
#
#  Normalement lancé par windows/install.ps1. Lancement manuel possible :
#     bash /chemin/vers/linux/setup.sh
#  Idempotent : peut être relancé sans risque (réapplique la configuration).
# =============================================================================
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CFG="$HOME/.config"
XF="$CFG/xfce4/xfconf/xfce-perchannel-xml"
BIN="$HOME/.local/bin"
WPD="$CFG/wallpapers/hacker"
RDP_PORT=3390

say()  { printf '\n\033[1;32m[+] %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[!] %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31m[x] %s\033[0m\n' "$*" >&2; exit 1; }

# --- 0. Vérifications ---------------------------------------------------------
[ "$(id -u)" -ne 0 ] || die "Lance ce script avec ton utilisateur normal (pas root)."
grep -q 'VERSION_ID="24.04"' /etc/os-release || warn "Conçu pour Ubuntu 24.04 : autre version détectée, on continue."
[ -d /run/systemd/system ] || die "systemd n'est pas actif. Ajoute [boot] systemd=true dans /etc/wsl.conf, fais 'wsl --shutdown' depuis Windows, puis relance."
sudo -v || die "sudo est nécessaire."

say "Fermeture d'une éventuelle session bureau ouverte"
pkill -u "$USER" -x xfce4-session 2>/dev/null; sleep 2
pkill -u "$USER" -x xfconfd 2>/dev/null; pkill -u "$USER" Xorg 2>/dev/null; sleep 1

mkdir -p "$XF" "$BIN" "$WPD" "$CFG/autostart" "$CFG/xfce4/panel" "$CFG/picom" \
         "$CFG/plank/dock1/launchers" "$CFG/fastfetch" "$CFG/gtk-3.0" "$CFG/gtk-4.0" \
         "$HOME/.local/share/dbus-1/services"

# --- 1. Paquets ----------------------------------------------------------------
say "Mise à jour du système"
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get full-upgrade -y

say "Installation du bureau et des outils"
TEMP_PKGS="sassc python3-pil"
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
  xfce4 xfce4-terminal xfce4-whiskermenu-plugin xfce4-genmon-plugin xfce4-taskmanager \
  xfce4-screenshooter xfce4-clipman-plugin thunar thunar-archive-plugin \
  mousepad ristretto file-roller plank picom \
  xrdp xorgxrdp dbus-x11 x11-xserver-utils \
  papirus-icon-theme fonts-inter fonts-jetbrains-mono fonts-dejavu-core \
  gtk2-engines-murrine gnome-themes-extra \
  cmatrix hollywood btop eza bat fzf curl git xz-utils fontconfig \
  $TEMP_PKGS lightdm-

say "Retrait des applis GNOME inutiles"
for p in gnome-terminal nautilus nautilus-extension-gnome-terminal; do
  dpkg -s "$p" >/dev/null 2>&1 && sudo DEBIAN_FRONTEND=noninteractive apt-get purge -y "$p" >/dev/null
done
# Services GNOME (agenda, contacts, comptes en ligne) neutralisés pour l'utilisateur
for f in /usr/share/dbus-1/services/*.service; do
  case "$(basename "$f")" in
    org.gnome.evolution.dataserver.*|org.gnome.OnlineAccounts*|org.gnome.Identity*)
      name=$(awk -F= '/^Name=/{print $2}' "$f")
      printf '[D-BUS Service]\nName=%s\nExec=/bin/false\n' "$name" > "$HOME/.local/share/dbus-1/services/$(basename "$f")" ;;
  esac
done
if [ -f /etc/xdg/autostart/org.gnome.Evolution-alarm-notify.desktop ]; then
  { cat /etc/xdg/autostart/org.gnome.Evolution-alarm-notify.desktop; echo 'Hidden=true'; } \
    > "$CFG/autostart/org.gnome.Evolution-alarm-notify.desktop"
fi
# Services ajoutés par "hollywood" : inutiles en fond
sudo systemctl disable --now atop atopacct plocate-updatedb.timer >/dev/null 2>&1 || true
[ -f /etc/updatedb.conf ] && ! grep -q 'PRUNEPATHS="/mnt' /etc/updatedb.conf && \
  sudo sed -i 's|^PRUNEPATHS="|PRUNEPATHS="/mnt |' /etc/updatedb.conf

# Terminal par défaut : celui de XFCE
sudo update-alternatives --set x-terminal-emulator /usr/bin/xfce4-terminal.wrapper >/dev/null 2>&1 || true
printf 'TerminalEmulator=xfce4-terminal\n' > "$CFG/xfce4/helpers.rc"

# --- 2. Outils externes (police, fastfetch, starship) -------------------------------
say "Police JetBrainsMono Nerd Font"
FONT_DIR="$HOME/.local/share/fonts/JetBrainsMonoNerd"
if [ ! -d "$FONT_DIR" ]; then
  mkdir -p "$FONT_DIR"
  curl -fL --retry 2 -o /tmp/JBM.tar.xz https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz \
    && tar -xJf /tmp/JBM.tar.xz -C "$FONT_DIR" || warn "Nerd Font non téléchargée."
  rm -f /tmp/JBM.tar.xz; fc-cache -f >/dev/null
fi

say "fastfetch et starship"
if ! command -v fastfetch >/dev/null; then
  curl -fL --retry 2 -o /tmp/fastfetch.deb https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-amd64.deb \
    && sudo apt-get install -y /tmp/fastfetch.deb >/dev/null || warn "fastfetch non installé."
  rm -f /tmp/fastfetch.deb
fi
command -v starship >/dev/null || curl -fsSL https://starship.rs/install.sh | sh -s -- -y >/dev/null || warn "starship non installé."

# --- 3. Thème ------------------------------------------------------------------------
say "Thème GTK (Tokyonight vert / noir) et icônes"
rm -rf /tmp/tn
if git clone -q --depth 1 https://github.com/Fausto-Korpsvart/Tokyonight-GTK-Theme.git /tmp/tn; then
  INST=$(find /tmp/tn -maxdepth 2 -name install.sh | head -1)
  [ -n "$INST" ] && (cd "$(dirname "$INST")" && bash ./install.sh -c dark -t green --tweaks black -l >/dev/null)
fi
rm -rf /tmp/tn
GTK=$(ls "$HOME/.themes" 2>/dev/null | grep -i green | grep -i dark | grep -vi hdpi | head -1)
[ -n "$GTK" ] || { warn "Thème Tokyonight absent : Adwaita-dark utilisé."; GTK="Adwaita-dark"; }
XFWM="Default-xhdpi"
[ -d "$HOME/.themes/$GTK-xhdpi/xfwm4" ] && XFWM="$GTK-xhdpi"
[ "$XFWM" = "Default-xhdpi" ] && [ -d "$HOME/.themes/$GTK/xfwm4" ] && XFWM="$GTK"

curl -fsSL https://raw.githubusercontent.com/PapirusDevelopmentTeam/papirus-folders/master/papirus-folders -o /tmp/papirus-folders \
  && sudo bash /tmp/papirus-folders -C green --theme Papirus-Dark >/dev/null || warn "Dossiers verts non appliqués."
rm -f /tmp/papirus-folders

# --- 4. Fonds d'écran ------------------------------------------------------------------
say "Génération des fonds d'écran"
rm -f "$WPD"/*.png
python3 "$HERE/wallpapers.py" "$WPD" || warn "Génération des fonds d'écran en échec."

# --- 5. Configuration XFCE (écrite hors session) ---------------------------------------------
say "Configuration du bureau"

cat > "$XF/xsettings.xml" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="$GTK"/>
    <property name="IconThemeName" type="string" value="Papirus-Dark"/>
  </property>
  <property name="Gtk" type="empty">
    <property name="FontName" type="string" value="JetBrainsMono Nerd Font 10"/>
    <property name="MonospaceFontName" type="string" value="JetBrainsMono Nerd Font 10"/>
    <property name="CursorThemeSize" type="int" value="48"/>
  </property>
  <property name="Gdk" type="empty">
    <property name="WindowScalingFactor" type="int" value="2"/>
  </property>
  <property name="Xft" type="empty">
    <property name="DPI" type="int" value="96"/>
    <property name="Antialias" type="int" value="1"/>
    <property name="HintStyle" type="string" value="hintslight"/>
    <property name="RGBA" type="string" value="rgb"/>
  </property>
</channel>
EOF

cat > "$XF/xfwm4.xml" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="theme" type="string" value="$XFWM"/>
    <property name="title_font" type="string" value="JetBrainsMono Nerd Font Bold 9"/>
    <property name="title_alignment" type="string" value="center"/>
    <property name="button_layout" type="string" value="O|HMC"/>
    <property name="use_compositing" type="bool" value="false"/>
    <property name="workspace_count" type="int" value="4"/>
    <property name="workspace_names" type="array">
      <value type="string" value="recon"/>
      <value type="string" value="exploit"/>
      <value type="string" value="dev"/>
      <value type="string" value="misc"/>
    </property>
    <property name="snap_to_border" type="bool" value="true"/>
    <property name="tile_on_move" type="bool" value="true"/>
  </property>
</channel>
EOF

# Favoris du menu : uniquement des applis présentes
FAV_XML=""
for pat in xfce4-terminal.desktop thunar.desktop '*mousepad.desktop' '*taskmanager.desktop' '*ristretto.desktop' xfce-settings-manager.desktop; do
  f=$(ls /usr/share/applications/$pat 2>/dev/null | head -1)
  [ -n "$f" ] && FAV_XML="$FAV_XML        <value type=\"string\" value=\"$(basename "$f")\"/>"$'\n'
done

cat > "$BIN/panel-stats.sh" <<'EOF'
#!/usr/bin/env bash
read -r _ a b c d _ < /proc/stat; sleep 0.5; read -r _ e f g h _ < /proc/stat
cpu=$(( (100*((e+f+g)-(a+b+c))) / ((e+f+g+h)-(a+b+c+d)+1) ))
ram=$(free | awk '/Mem:/{printf "%d", $3*100/$2}')
ip=$(hostname -I | awk '{print $1}')
echo "<txt><span foreground='#39ff14'>  ${cpu}%</span>   <span foreground='#00e5ff'>  ${ram}%</span>   <span foreground='#c77dff'>󰩟 ${ip}</span>  </txt>"
echo "<tool>CPU ${cpu}% · RAM ${ram}% · IP ${ip}</tool>"
EOF
chmod +x "$BIN/panel-stats.sh"
printf 'Command=%s\nUseLabel=0\nText=\nUpdatePeriod=3000\nFont=JetBrainsMono Nerd Font 9\n' "$BIN/panel-stats.sh" > "$CFG/xfce4/panel/genmon-6.rc"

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
      <property name="size" type="uint" value="28"/>
      <property name="icon-size" type="uint" value="16"/>
      <property name="background-style" type="uint" value="1"/>
      <property name="background-rgba" type="array">
        <value type="double" value="0.0"/><value type="double" value="0.0"/>
        <value type="double" value="0.0"/><value type="double" value="0.88"/>
      </property>
      <property name="plugin-ids" type="array">
        <value type="int" value="1"/><value type="int" value="2"/><value type="int" value="3"/>
        <value type="int" value="4"/><value type="int" value="5"/><value type="int" value="6"/>
        <value type="int" value="7"/><value type="int" value="8"/>
      </property>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="string" value="whiskermenu">
      <property name="button-title" type="string" value=" root"/>
      <property name="show-button-title" type="bool" value="true"/>
      <property name="button-icon" type="string" value="utilities-terminal"/>
      <property name="menu-width" type="int" value="520"/>
      <property name="menu-height" type="int" value="560"/>
      <property name="menu-opacity" type="int" value="94"/>
      <property name="launcher-show-description" type="bool" value="false"/>
      <property name="category-icon-size" type="int" value="0"/>
      <property name="item-icon-size" type="int" value="1"/>
      <property name="profile-shape" type="int" value="2"/>
      <property name="default-category" type="int" value="0"/>
      <property name="position-categories-alternate" type="bool" value="true"/>
      <property name="show-command-lockscreen" type="bool" value="false"/>
      <property name="show-command-switchuser" type="bool" value="false"/>
      <property name="show-command-menueditor" type="bool" value="false"/>
      <property name="show-command-settings" type="bool" value="true"/>
      <property name="show-command-logoutuser" type="bool" value="true"/>
      <property name="show-command-shutdown" type="bool" value="false"/>
      <property name="show-command-restart" type="bool" value="false"/>
      <property name="show-command-suspend" type="bool" value="false"/>
      <property name="show-command-hibernate" type="bool" value="false"/>
      <property name="favorites" type="array">
$FAV_XML      </property>
    </property>
    <property name="plugin-2" type="string" value="pager">
      <property name="rows" type="uint" value="1"/>
      <property name="miniature-view" type="bool" value="false"/>
    </property>
    <property name="plugin-3" type="string" value="separator">
      <property name="expand" type="bool" value="true"/><property name="style" type="uint" value="0"/>
    </property>
    <property name="plugin-4" type="string" value="clock">
      <property name="mode" type="uint" value="2"/>
      <property name="digital-layout" type="uint" value="3"/>
      <property name="digital-time-format" type="string" value="%a %d %b  ·  %H:%M:%S"/>
    </property>
    <property name="plugin-5" type="string" value="separator">
      <property name="expand" type="bool" value="true"/><property name="style" type="uint" value="0"/>
    </property>
    <property name="plugin-6" type="string" value="genmon">
      <property name="command" type="string" value="$BIN/panel-stats.sh"/>
      <property name="update-period" type="int" value="3000"/>
      <property name="use-label" type="bool" value="false"/>
    </property>
    <property name="plugin-7" type="string" value="systray"/>
    <property name="plugin-8" type="string" value="actions"/>
  </property>
</channel>
EOF

cat > "$XF/xfce4-terminal.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-terminal" version="1.0">
  <property name="font-use-system" type="bool" value="false"/>
  <property name="font-name" type="string" value="JetBrainsMono Nerd Font 11"/>
  <property name="color-use-theme" type="bool" value="false"/>
  <property name="color-foreground" type="string" value="#c5ffd0"/>
  <property name="color-background" type="string" value="#05080a"/>
  <property name="color-cursor" type="string" value="#39ff14"/>
  <property name="color-bold-is-bright" type="bool" value="true"/>
  <property name="color-palette" type="string" value="#0a0e14;#ff3860;#39ff14;#ffe066;#00b3ff;#c77dff;#00e5ff;#c7d0d9;#4b5563;#ff5c7a;#7dff6a;#fff08a;#33c4ff;#d9a3ff;#5cf2ff;#ffffff"/>
  <property name="background-mode" type="string" value="TERMINAL_BACKGROUND_TRANSPARENT"/>
  <property name="background-darkness" type="double" value="0.86"/>
  <property name="misc-menubar-default" type="bool" value="false"/>
  <property name="misc-cursor-shape" type="string" value="TERMINAL_CURSOR_SHAPE_BLOCK"/>
  <property name="misc-cursor-blinks" type="bool" value="true"/>
  <property name="scrolling-bar" type="string" value="TERMINAL_SCROLLBAR_NONE"/>
  <property name="title-mode" type="string" value="TERMINAL_TITLE_HIDE"/>
</channel>
EOF

cat > "$XF/thunar.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="thunar" version="1.0">
  <property name="last-menubar-visible" type="bool" value="false"/>
  <property name="last-statusbar-visible" type="bool" value="false"/>
  <property name="last-view" type="string" value="ThunarIconView"/>
  <property name="last-icon-view-zoom-level" type="string" value="THUNAR_ZOOM_LEVEL_100_PERCENT"/>
  <property name="misc-show-delete-action" type="bool" value="true"/>
</channel>
EOF

cat > "$XF/xfce4-desktop.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-desktop" version="1.0">
  <property name="desktop-icons" type="empty">
    <property name="style" type="int" value="0"/>
  </property>
</channel>
EOF

# --- 6. Style GTK (menus, menu Whisker, barre) ---------------------------------------------
cp "$HERE/gtk.css" "$CFG/gtk-3.0/gtk.css"
for v in 3.0 4.0; do
  printf '[Settings]\ngtk-theme-name=%s\ngtk-icon-theme-name=Papirus-Dark\ngtk-font-name=JetBrainsMono Nerd Font 10\ngtk-application-prefer-dark-theme=1\n' "$GTK" > "$CFG/gtk-$v/settings.ini"
done

# --- 7. Effets (picom) et dock (Plank) ------------------------------------------------------
cp "$HERE/picom.conf" "$CFG/picom/picom.conf"
rm -f "$CFG/plank/dock1/launchers/"*.dockitem
for pat in xfce4-terminal.desktop thunar.desktop '*mousepad.desktop' '*ristretto.desktop' '*taskmanager.desktop' xfce-settings-manager.desktop; do
  f=$(ls /usr/share/applications/$pat 2>/dev/null | head -1)
  if [ -n "$f" ]; then
    printf '[PlankDockItemPreferences]\nLauncher=file://%s\n' "$f" > "$CFG/plank/dock1/launchers/$(basename "$f" .desktop).dockitem"
  fi
done
printf '[Desktop Entry]\nType=Application\nName=picom\nExec=picom --config %s\n' "$CFG/picom/picom.conf" > "$CFG/autostart/picom.desktop"
printf '[Desktop Entry]\nType=Application\nName=Plank\nExec=sh -c "sleep 2; plank"\n' > "$CFG/autostart/plank.desktop"

# Réglages appliqués à la 1re ouverture de session (nécessitent la session active)
cp "$HERE/firstrun.sh" "$BIN/cyber-firstrun.sh"; chmod +x "$BIN/cyber-firstrun.sh"
printf '[Desktop Entry]\nType=Application\nName=cyber-firstrun\nExec=%s\n' "$BIN/cyber-firstrun.sh" > "$CFG/autostart/cyber-firstrun.desktop"

# --- 8. Terminal : prompt, fastfetch, alias -------------------------------------------------
say "Prompt et terminal"
cp "$HERE/starship.toml" "$CFG/starship.toml"
cp "$HERE/fastfetch.jsonc" "$CFG/fastfetch/config.jsonc"
sed -i '/# --- ajouts setup-omarchy-wsl ---/,+4d; /# --- rice-hacker ---/,/# --- fin rice-hacker ---/d; /# --- wsl-cyber-desktop ---/,/# --- fin wsl-cyber-desktop ---/d' "$HOME/.bashrc"
cat >> "$HOME/.bashrc" <<'EOF'
# --- wsl-cyber-desktop ---
command -v starship >/dev/null && eval "$(starship init bash)"
alias ls='eza --icons --group-directories-first'
alias ll='eza -la --icons --group-directories-first'
alias bat='batcat'
alias hack='cmatrix -b -C green'
[ -n "${XRDP_SESSION:-}" ] && [ -z "${FF_SHOWN:-}" ] && command -v fastfetch >/dev/null && { export FF_SHOWN=1; fastfetch; }
# --- fin wsl-cyber-desktop ---
EOF

# --- 9. Session Bureau à distance (xrdp) ----------------------------------------------------
say "Session Bureau à distance"
printf '%s\n' \
  'unset WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS' \
  'export GDK_BACKEND=x11 QT_QPA_PLATFORM=xcb XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=XFCE ADW_DEBUG_COLOR_SCHEME=prefer-dark' \
  'exec dbus-run-session -- env -u WAYLAND_DISPLAY startxfce4' > "$HOME/.xsession"
chmod +x "$HOME/.xsession"
rm -f "$HOME/.Xresources"

X=/etc/xrdp/xrdp.ini
sudo sed -i "s/^port=3389$/port=$RDP_PORT/" "$X"
if grep -q '^autorun=' "$X"; then sudo sed -i 's/^autorun=.*/autorun=Xorg/' "$X"; else sudo sed -i '/^\[Globals\]/a autorun=Xorg' "$X"; fi
sudo sed -i 's/^ls_title=.*/ls_title=Cyber Desktop/; s/^ls_top_window_bg_color=.*/ls_top_window_bg_color=05080a/; s/^ls_bg_color=.*/ls_bg_color=0a0e14/; s/^blue=.*/blue=39ff14/' "$X"
sudo mkdir -p /etc/polkit-1/rules.d
printf '%s\n' 'polkit.addRule(function(action, subject) {' \
  '  if (action.id.indexOf("org.freedesktop.color-manager.") == 0) { return polkit.Result.YES; }' '});' \
  | sudo tee /etc/polkit-1/rules.d/45-allow-colord.rules >/dev/null
sudo systemctl enable xrdp >/dev/null 2>&1
sudo systemctl restart xrdp

# --- 10. Ménage ---------------------------------------------------------------------------------
say "Ménage"
sudo DEBIAN_FRONTEND=noninteractive apt-get purge -y $TEMP_PKGS >/dev/null
sudo DEBIAN_FRONTEND=noninteractive apt-get autoremove --purge -y >/dev/null
sudo apt-get clean

say "Installation Linux terminée (thème : $GTK)."

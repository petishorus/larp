#!/usr/bin/env bash
# description: noir + vert néon, barre façon Kali, matrix
# =============================================================================
#  Rice « hacker » — exemple complet de rice WSL Desktop
#  Thème Tokyonight Green/Black, Papirus vert, JetBrainsMono Nerd Font, barre
#  façon Kali (root, espaces recon/exploit/dev/misc, CPU/RAM/IP), dock Plank,
#  halo néon (picom), menus restylés, terminal néon + prompt Kali + fastfetch,
#  3 fonds d'écran générés en rotation, cmatrix / hollywood.
# =============================================================================
set -uo pipefail
HERE="${WSLD_RICE_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
. "${WSLD_ROOT:-$HOME/.local/share/wsl-desktop}/linux/lib.sh"

rice_begin hacker

# --- Paquets -----------------------------------------------------------------
say "Paquets du rice"
apt_install xfce4-genmon-plugin plank picom gtk2-engines-murrine gnome-themes-extra \
            cmatrix hollywood btop eza bat fzf sassc python3-pil
# Services de fond installés par hollywood : inutiles
sudo systemctl disable --now atop atopacct plocate-updatedb.timer >/dev/null 2>&1 || true
[ -f /etc/updatedb.conf ] && ! grep -q 'PRUNEPATHS="/mnt' /etc/updatedb.conf && \
  sudo sed -i 's|^PRUNEPATHS="|PRUNEPATHS="/mnt |' /etc/updatedb.conf

FONT_DIR="$HOME/.local/share/fonts/JetBrainsMonoNerd"
if [ ! -d "$FONT_DIR" ]; then
  mkdir -p "$FONT_DIR"
  curl -fL --retry 2 -o /tmp/JBM.tar.xz https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz \
    && tar -xJf /tmp/JBM.tar.xz -C "$FONT_DIR"; rm -f /tmp/JBM.tar.xz; fc-cache -f >/dev/null
fi
if ! command -v fastfetch >/dev/null; then
  curl -fL --retry 2 -o /tmp/ff.deb https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-amd64.deb \
    && sudo apt-get install -y /tmp/ff.deb >/dev/null; rm -f /tmp/ff.deb
fi
command -v starship >/dev/null || curl -fsSL https://starship.rs/install.sh | sh -s -- -y >/dev/null

# --- Thème -------------------------------------------------------------------------
say "Thème Tokyonight Green / Black"
GTK=$(ls "$HOME/.themes" 2>/dev/null | grep -i '^Tokyonight' | grep -i green | grep -i dark | grep -vi hdpi | head -1)
if [ -z "$GTK" ]; then
  rm -rf /tmp/tn && git clone -q --depth 1 https://github.com/Fausto-Korpsvart/Tokyonight-GTK-Theme.git /tmp/tn
  INST=$(find /tmp/tn -maxdepth 2 -name install.sh | head -1)
  [ -n "$INST" ] && (cd "$(dirname "$INST")" && bash ./install.sh -c dark -t green --tweaks black >/dev/null)
  rm -rf /tmp/tn
  GTK=$(ls "$HOME/.themes" 2>/dev/null | grep -i '^Tokyonight' | grep -i green | grep -i dark | grep -vi hdpi | head -1)
fi
[ -n "$GTK" ] || { warn "Thème non installé : Adwaita-dark utilisé."; GTK="Adwaita-dark"; }
# Applis GTK4 (libadwaita) : thème lié dans ~/.config/gtk-4.0, retiré par « rice reset »
if [ -d "$HOME/.themes/$GTK/gtk-4.0" ]; then
  for f in gtk.css gtk-dark.css assets; do
    ln -sfn "$HOME/.themes/$GTK/gtk-4.0/$f" "$CFG/gtk-4.0/$f"; managed "$CFG/gtk-4.0/$f"
  done
fi

mkdir -p "$STATE/bin"
[ -x "$STATE/bin/papirus-folders" ] || curl -fsSL -o "$STATE/bin/papirus-folders" \
  https://raw.githubusercontent.com/PapirusDevelopmentTeam/papirus-folders/master/papirus-folders
chmod +x "$STATE/bin/papirus-folders" && sudo "$STATE/bin/papirus-folders" -C green --theme Papirus-Dark >/dev/null

write_xsettings "$GTK" "Papirus-Dark" "JetBrainsMono Nerd Font 10" "JetBrainsMono Nerd Font 10"
write_xfwm "$GTK" "JetBrainsMono Nerd Font Bold 9" "recon exploit dev misc"

# --- Fonds d'écran -------------------------------------------------------------------
say "Fonds d'écran"
WPD="$CFG/wallpapers/hacker"; mkdir -p "$WPD"; managed "$WPD"
python3 "$HERE/wallpapers.py" "$WPD" || warn "Génération des fonds d'écran en échec."

# --- Barre du haut façon Kali ------------------------------------------------------------
say "Barre, dock, terminal"
cp "$HERE/panel-stats.sh" "$BIN/wsld-panel-stats.sh"; chmod +x "$BIN/wsld-panel-stats.sh"; managed "$BIN/wsld-panel-stats.sh"
mkdir -p "$CFG/xfce4/panel"
printf 'Command=%s\nUseLabel=0\nText=\nUpdatePeriod=3000\nFont=JetBrainsMono Nerd Font 9\n' "$BIN/wsld-panel-stats.sh" > "$CFG/xfce4/panel/genmon-6.rc"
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
      <property name="position-categories-alternate" type="bool" value="true"/>
      <property name="show-command-lockscreen" type="bool" value="false"/>
      <property name="show-command-switchuser" type="bool" value="false"/>
      <property name="show-command-menueditor" type="bool" value="false"/>
      <property name="show-command-shutdown" type="bool" value="false"/>
      <property name="show-command-restart" type="bool" value="false"/>
      <property name="show-command-suspend" type="bool" value="false"/>
      <property name="show-command-hibernate" type="bool" value="false"/>
      <property name="favorites" type="array">
$(favorites_xml xfce4-terminal.desktop thunar.desktop '*mousepad.desktop' '*taskmanager.desktop' '*ristretto.desktop' xfce-settings-manager.desktop)      </property>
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
      <property name="command" type="string" value="$BIN/wsld-panel-stats.sh"/>
      <property name="update-period" type="int" value="3000"/>
      <property name="use-label" type="bool" value="false"/>
    </property>
    <property name="plugin-7" type="string" value="systray"/>
    <property name="plugin-8" type="string" value="actions"/>
  </property>
</channel>
EOF

# --- Terminal, gestionnaire de fichiers, bureau ----------------------------------------------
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
  <property name="misc-show-delete-action" type="bool" value="true"/>
</channel>
EOF
cat > "$XF/xfce4-desktop.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-desktop" version="1.0">
  <property name="desktop-icons" type="empty"><property name="style" type="int" value="0"/></property>
</channel>
EOF

# --- Style GTK, effets, dock ------------------------------------------------------------------
cp "$HERE/gtk.css" "$CFG/gtk-3.0/gtk.css"; managed "$CFG/gtk-3.0/gtk.css"
mkdir -p "$CFG/picom"; cp "$HERE/picom.conf" "$CFG/picom/picom.conf"; managed "$CFG/picom"
autostart picom "picom --config $CFG/picom/picom.conf"
mkdir -p "$CFG/plank/dock1/launchers"; rm -f "$CFG/plank/dock1/launchers/"*.dockitem; managed "$CFG/plank"
for pat in xfce4-terminal.desktop thunar.desktop '*mousepad.desktop' '*ristretto.desktop' '*taskmanager.desktop' xfce-settings-manager.desktop; do
  f=$(ls /usr/share/applications/$pat 2>/dev/null | head -1)
  [ -n "$f" ] && printf '[PlankDockItemPreferences]\nLauncher=file://%s\n' "$f" > "$CFG/plank/dock1/launchers/$(basename "$f" .desktop).dockitem"
done
autostart plank 'sh -c "sleep 2; plank"'
on_first_session hacker "$HERE/firstrun.sh"

# --- Shell : prompt façon Kali, fastfetch, alias -----------------------------------------------
cp "$HERE/starship.toml" "$STATE/starship.toml"; managed "$STATE/starship.toml"
mkdir -p "$CFG/fastfetch"; cp "$HERE/fastfetch.jsonc" "$CFG/fastfetch/config.jsonc"; managed "$CFG/fastfetch"
shell_rc <<'EOF'
export STARSHIP_CONFIG="$HOME/.config/wsl-desktop/starship.toml"
command -v starship >/dev/null && eval "$(starship init bash)"
alias ls='eza --icons --group-directories-first'
alias ll='eza -la --icons --group-directories-first'
alias bat='batcat'
alias hack='cmatrix -b -C green'
[ -n "${XRDP_SESSION:-}" ] && [ -z "${FF_SHOWN:-}" ] && command -v fastfetch >/dev/null && { export FF_SHOWN=1; fastfetch; }
EOF

# --- Ménage des outils temporaires -------------------------------------------------------------
sudo DEBIAN_FRONTEND=noninteractive apt-get purge -y sassc python3-pil >/dev/null
sudo DEBIAN_FRONTEND=noninteractive apt-get autoremove --purge -y >/dev/null

rice_end
echo "Raccourcis : Alt+Espace menu · Alt+Entrée terminal · Alt+E fichiers · Alt+M matrix"
echo "Terminal   : hack (cmatrix) · hollywood · fastfetch"

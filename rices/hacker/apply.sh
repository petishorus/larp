#!/usr/bin/env bash
# shellcheck shell=bash disable=SC2034
# =============================================================================
#  "hacker" rice: a complete WSL Desktop rice example
#  Tokyonight Green/Black theme, green Papirus, JetBrainsMono Nerd Font, Kali-style
#  bar (root, recon/exploit/dev/misc workspaces, CPU/RAM/IP), Plank dock,
#  neon glow (picom), restyled menus, neon terminal + Kali prompt + fastfetch,
#  3 generated rotating wallpapers, cmatrix / hollywood.
# =============================================================================
# Format v2: sourced by "rice apply hacker" after the settings of rice.toml.
# Available: the helpers of linux/lib.sh, $HERE (this folder), $RICE_DATA (copy of assets/).

# Packages, terminal colors and window colors come from rice.toml.
# Temporary build tools (theme and wallpaper generation), removed at the end.
apt_install sassc python3-pil >/dev/null
# Background services installed by hollywood: not needed
sudo systemctl disable --now atop atopacct plocate-updatedb.timer >/dev/null 2>&1 || true
[ -f /etc/updatedb.conf ] && ! grep -q 'PRUNEPATHS="/mnt' /etc/updatedb.conf && \
  sudo sed -i 's|^PRUNEPATHS="|PRUNEPATHS="/mnt |' /etc/updatedb.conf

say "Fonts and tools"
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

# --- Theme -------------------------------------------------------------------------
say "Tokyonight Green / Black theme"
GTK=$(ls "$HOME/.themes" 2>/dev/null | grep -i '^Tokyonight' | grep -i green | grep -i dark | grep -vi hdpi | head -1)
if [ -z "$GTK" ]; then
  rm -rf /tmp/tn && git clone -q --depth 1 https://github.com/Fausto-Korpsvart/Tokyonight-GTK-Theme.git /tmp/tn
  INST=$(find /tmp/tn -maxdepth 2 -name install.sh | head -1)
  [ -n "$INST" ] && (cd "$(dirname "$INST")" && bash ./install.sh -c dark -t green --tweaks black >/dev/null)
  rm -rf /tmp/tn
  GTK=$(ls "$HOME/.themes" 2>/dev/null | grep -i '^Tokyonight' | grep -i green | grep -i dark | grep -vi hdpi | head -1)
fi
[ -n "$GTK" ] || { warn "Theme not installed: using Adwaita-dark."; GTK="Adwaita-dark"; }
# GTK4 (libadwaita) apps: theme linked in ~/.config/gtk-4.0, removed by "rice reset"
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

# --- Wallpapers -------------------------------------------------------------------
say "Wallpapers"
WPD="$CFG/wallpapers/hacker"; mkdir -p "$WPD"; managed "$WPD"
python3 "$HERE/wallpapers.py" "$WPD" || warn "Wallpaper generation failed."
set_wallpaper "$WPD" 20   # rotate every 20 min

# --- Kali-style top bar ------------------------------------------------------------
say "Bar, dock, terminal"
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

# --- File manager, desktop ----------------------------------------------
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

# --- GTK style, effects ------------------------------------------------------------------
cp "$HERE/gtk.css" "$CFG/gtk-3.0/gtk.css"; managed "$CFG/gtk-3.0/gtk.css"
cp "$HERE/picom.conf" "$CFG/picom/picom.conf"   # replaces the default effects (dock and picom come from the default look)
on_first_session hacker "$HERE/firstrun.sh"

# --- Shell: Kali-style prompt, fastfetch, aliases -----------------------------------------------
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

# --- Remove temporary build tools -------------------------------------------------------------
sudo DEBIAN_FRONTEND=noninteractive apt-get purge -y sassc python3-pil >/dev/null
sudo DEBIAN_FRONTEND=noninteractive apt-get autoremove --purge -y >/dev/null

echo "Shortcuts: Alt+Space menu · Alt+Enter terminal · Alt+E files · Alt+M matrix"
echo "Terminal:  hack (cmatrix) · hollywood · fastfetch"

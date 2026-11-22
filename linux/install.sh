#!/usr/bin/env bash
# =============================================================================
#  WSL Desktop — linux/install.sh
#  Installs the base: XFCE desktop + Remote Desktop server (xrdp, port 3390),
#  the "rice" command, then applies the default look (or the requested rice).
#
#  Normally run by windows/install.ps1. Manually:
#     bash linux/install.sh [--scale 1|2] [--dpi 96] [--rice <nom>] [--quick] [--firefox]
#  Safe to re-run (= update): the active rice is re-applied as is,
#  unless --rice is given. --quick skips packages (fast test of a change).
# =============================================================================
set -uo pipefail
export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:$HOME/.local/bin:$PATH"
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export WSLD_ROOT="$HOME/.local/share/wsl-desktop"
RDP_PORT=3390
OPT_SCALE=""; OPT_DPI=""; OPT_RICE=""; QUICK=0; FIREFOX=0
while [ $# -gt 0 ]; do
  case "$1" in
    --scale) OPT_SCALE="$2"; shift 2 ;;
    --dpi)   OPT_DPI="$2";   shift 2 ;;
    --rice)  OPT_RICE="$2";  shift 2 ;;
    --quick) QUICK=1; shift ;;
    --firefox) FIREFOX=1; shift ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

# --- 0. Copy the project to ~/.local/share/wsl-desktop -------------------------
mkdir -p "$WSLD_ROOT"
if [ "$SRC" != "$WSLD_ROOT" ]; then
  rm -rf "$WSLD_ROOT/linux" "$WSLD_ROOT/rices" "$WSLD_ROOT/assets" "$WSLD_ROOT/docs"
  cp -r "$SRC/linux" "$SRC/rices" "$SRC/assets" "$WSLD_ROOT/"
  # Rice guide + notes for AI assistants, readable offline (~/.local/share/wsl-desktop)
  mkdir -p "$WSLD_ROOT/docs"; cp "$SRC/docs/RICES.md" "$WSLD_ROOT/docs/" 2>/dev/null
  cp "$SRC/CLAUDE.md" "$SRC/CONTRIBUTING.md" "$WSLD_ROOT/" 2>/dev/null
fi
. "$WSLD_ROOT/linux/lib.sh"

[ "$(id -u)" -ne 0 ] || die "Run this script as your normal user (not root)."
grep -q 'VERSION_ID="24.04"' /etc/os-release || warn "Made for Ubuntu 24.04: another version was detected."
[ -d /run/systemd/system ] || die "systemd is not running: add [boot] systemd=true to /etc/wsl.conf, run 'wsl --shutdown', then try again."
sudo -v || die "sudo is required."
in_session || stop_session   # from inside the desktop: closed at the end by the rice command

# Display
[ -n "$OPT_SCALE" ] && printf 'SCALE=%s\nDPI=%s\n' "$OPT_SCALE" "${OPT_DPI:-96}" > "$STATE/display.conf"
. "$STATE/display.conf" 2>/dev/null || true

PREV=$(cat "$STATE/installed" 2>/dev/null | head -1)
NEW="$(tr -d '\r\n' < "$SRC/VERSION" 2>/dev/null)$(git -C "$SRC" rev-parse --short HEAD 2>/dev/null | sed 's/^/+/')"
[ -n "$PREV" ] && say "Updating: ${PREV} -> ${NEW}" || say "New installation: ${NEW}"

# --- 1. Packages (skipped with --quick) ------------------------------------------------------
if [ "$QUICK" -eq 0 ]; then
say "Updating the system"
# Repair an interrupted package install (power cut, Ctrl+C…)
sudo DEBIAN_FRONTEND=noninteractive dpkg --configure -a
sudo apt-get update || die "apt-get update failed (network?)."
sudo DEBIAN_FRONTEND=noninteractive apt-get full-upgrade -y || die "Ubuntu update failed (see above)."

say "Installing the XFCE desktop and the Remote Desktop server"
apt_install \
  xfce4 xfce4-terminal xfce4-whiskermenu-plugin xfce4-taskmanager xfce4-screenshooter \
  thunar thunar-archive-plugin mousepad ristretto file-roller \
  xrdp xorgxrdp dbus-x11 x11-xserver-utils \
  plank picom greybird-gtk-theme papirus-icon-theme gtk2-engines-murrine gnome-themes-extra \
  fonts-inter fonts-jetbrains-mono fonts-dejavu-core \
  curl git xz-utils fontconfig wslu xinput xserver-xephyr python3-xlib python3-gi python3-gi-cairo gir1.2-gtk-3.0 x11-utils xclip inotify-tools wmctrl \
  lightdm- || die "Package installation failed (see above)."

if ! ls "$HOME/.themes" 2>/dev/null | grep -qi '^WhiteSur'; then
  say "WhiteSur theme (macOS-like)"
  apt_install sassc libglib2.0-dev-bin libxml2-utils >/dev/null
  rm -rf /tmp/whitesur
  if git clone -q --depth 1 https://github.com/vinceliuice/WhiteSur-gtk-theme.git /tmp/whitesur; then
    (cd /tmp/whitesur && bash ./install.sh -c dark < /dev/null > /tmp/whitesur.log 2>&1) \
      || warn "WhiteSur install failed (see /tmp/whitesur.log): using a fallback theme."
  fi
  rm -rf /tmp/whitesur
  sudo DEBIAN_FRONTEND=noninteractive apt-get purge -y sassc libglib2.0-dev-bin libxml2-utils >/dev/null 2>&1
fi

say "Removing unused GNOME apps and services"
for p in gnome-terminal nautilus nautilus-extension-gnome-terminal; do
  dpkg -s "$p" >/dev/null 2>&1 && sudo DEBIAN_FRONTEND=noninteractive apt-get purge -y "$p" >/dev/null
done
mkdir -p "$HOME/.local/share/dbus-1/services"
for f in /usr/share/dbus-1/services/*.service; do
  case "$(basename "$f")" in
    org.gnome.evolution.dataserver.*|org.gnome.OnlineAccounts*|org.gnome.Identity*)
      printf '[D-BUS Service]\nName=%s\nExec=/bin/false\n' "$(awk -F= '/^Name=/{print $2}' "$f")" \
        > "$HOME/.local/share/dbus-1/services/$(basename "$f")" ;;
  esac
done
[ -f /etc/xdg/autostart/org.gnome.Evolution-alarm-notify.desktop ] && \
  { cat /etc/xdg/autostart/org.gnome.Evolution-alarm-notify.desktop; echo 'Hidden=true'; } \
  > "$CFG/autostart/org.gnome.Evolution-alarm-notify.desktop"

fi  # fin des paquets

sudo update-alternatives --set x-terminal-emulator /usr/bin/xfce4-terminal.wrapper >/dev/null 2>&1 || true
# Browser: links open in the default Windows browser (wslview)
mkdir -p "$HOME/.local/share/xfce4/helpers"
printf '%s\n' '[Desktop Entry]' 'NoDisplay=true' 'Version=1.0' 'Type=X-XFCE-Helper' 'X-XFCE-Category=WebBrowser' \
  'Name=Windows browser' 'Icon=web-browser' 'X-XFCE-Commands=wslview' 'X-XFCE-CommandsWithParameter=wslview "%s"' \
  > "$HOME/.local/share/xfce4/helpers/wslview.desktop"
mkdir -p "$CFG/xfce4"; printf 'TerminalEmulator=xfce4-terminal\nWebBrowser=wslview\nFileManager=thunar\n' > "$CFG/xfce4/helpers.rc"
command -v wslview >/dev/null && sudo update-alternatives --install /usr/bin/x-www-browser x-www-browser "$(command -v wslview)" 60 >/dev/null 2>&1

# --- 2. "rice" command and shell ------------------------------------------------------
say "rice command"
chmod +x "$WSLD_ROOT/linux/rice" "$WSLD_ROOT"/rices/*/apply.sh 2>/dev/null
ln -sf "$WSLD_ROOT/linux/rice" "$BIN/rice"
chmod +x "$WSLD_ROOT/linux/xephyr-session.sh"; ln -sf "$WSLD_ROOT/linux/xephyr-session.sh" "$BIN/wsld-xephyr-session"
# Remove blocks from older versions, then add the WSL Desktop block
sed -i '/# --- ajouts setup-omarchy-wsl ---/,+4d; /# --- rice-hacker ---/,/# --- fin rice-hacker ---/d; /# --- wsl-cyber-desktop ---/,/# --- fin wsl-cyber-desktop ---/d; /# --- wsl-desktop ---/,/# --- fin wsl-desktop ---/d' "$HOME/.bashrc"
cat >> "$HOME/.bashrc" <<'EOF'
# --- wsl-desktop ---
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac
[ -f "$HOME/.config/wsl-desktop/shell.sh" ] && . "$HOME/.config/wsl-desktop/shell.sh"
# --- fin wsl-desktop ---
EOF
# Leftovers from older versions
rm -f "$CFG/autostart/"{picom,plank,cyber-firstrun,rice-apply,xfce-firstrun}.desktop \
      "$BIN/"{cyber-firstrun.sh,rice-apply.sh,xfce-firstrun.sh} "$CFG/gtk-3.0/gtk.css" "$CFG/starship.toml"

# Ctrl+Alt+F (window <-> full screen): wait until Ctrl/Alt/F are released before
# asking for the switch, otherwise the reconnection leaves them "pressed" on the Linux side.
cat > "$BIN/wsld-toggle-fullscreen" <<'EOF'
#!/usr/bin/env bash
# Ctrl+Alt+F: window <-> full screen.
#   WSLg: tells the window (wsld-frame.py), which switches itself.
#   Remote Desktop: tells the Windows launcher, which reconnects in the other mode.
if [ "${WSLD_TRANSPORT:-}" = "wslg" ]; then pkill -USR1 -u "$USER" -f wsld-frame.py; exit 0; fi
d=$(cat "$HOME/.config/wsl-desktop/winapp" 2>/dev/null) || exit 0
if ! xinput query-state "Virtual core keyboard" >/dev/null 2>&1; then sleep 1.2; touch "$d/toggle"; exit 0; fi
for _ in $(seq 30); do
  xinput query-state "Virtual core keyboard" 2>/dev/null | grep -Eq 'key\[(37|64|105|108|41)\]=down' || break
  sleep 0.1
done
sleep 0.2
touch "$d/toggle"
EOF
chmod +x "$BIN/wsld-toggle-fullscreen"
ln -sf "$WSLD_ROOT/linux/firefox.sh" "$BIN/wsld-firefox"   # optional Firefox: wsld-firefox

# Terminal: Ctrl+V pastes like everywhere else (Ctrl+C keeps stopping programs; copy = Ctrl+Shift+C)
ACC="$HOME/.config/xfce4/terminal/accels.scm"; mkdir -p "${ACC%/*}"; touch "$ACC"
grep -q 'terminal-window/paste"' "$ACC" || echo '(gtk_accel_path "<Actions>/terminal-window/paste" "<Primary>v")' >> "$ACC"

# --- 3. Remote Desktop session (xrdp) ---------------------------------------------------
say "Remote Desktop session"
# X11 forced: otherwise XFCE tries WSLg's Wayland display and the screen stays black
printf '%s\n' \
  'unset WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS' \
  'export GDK_BACKEND=x11 QT_QPA_PLATFORM=xcb XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=XFCE ADW_DEBUG_COLOR_SCHEME=prefer-dark' \
  '"$HOME/.local/share/wsl-desktop/linux/session-scale.sh"' \
  'SESSION=$(cat "$HOME/.config/wsl-desktop/session" 2>/dev/null); [ -n "$SESSION" ] || SESSION=startxfce4' \
  'exec dbus-run-session -- env -u WAYLAND_DISPLAY SESSION="$SESSION" sh -c '"'"'"$HOME/.local/share/wsl-desktop/linux/dock-follow.sh" & exec $SESSION'"'"'' > "$HOME/.xsession"
chmod +x "$HOME/.xsession"; rm -f "$HOME/.Xresources"

# WSLg taskbar icon: WSLg picks the icon of the .desktop file matching the window class
# (wsl-desktop, set by wsld-frame.py). NoDisplay keeps it out of the Windows Start menu.
mkdir -p "$HOME/.local/share/applications" "$HOME/.local/share/icons/hicolor/256x256/apps"
cp "$WSLD_ROOT/assets/wsl-desktop.png" "$HOME/.local/share/icons/hicolor/256x256/apps/wsl-desktop.png"
rm -f "$HOME/.local/share/applications/Xephyr.desktop"
cat > "$HOME/.local/share/applications/wsl-desktop.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=WSL Desktop
Exec=$HOME/.local/bin/wsld-xephyr-session
Icon=$HOME/.local/share/icons/hicolor/256x256/apps/wsl-desktop.png
StartupWMClass=wsl-desktop
Terminal=false
NoDisplay=true
DESK

X=/etc/xrdp/xrdp.ini
sudo sed -i "s/^port=3389$/port=$RDP_PORT/" "$X"
if grep -q '^autorun=' "$X"; then sudo sed -i 's/^autorun=.*/autorun=Xorg/' "$X"; else sudo sed -i '/^\[Globals\]/a autorun=Xorg' "$X"; fi
sudo sed -i 's/^ls_title=.*/ls_title=WSL Desktop/; s/^ls_top_window_bg_color=.*/ls_top_window_bg_color=1e1e2e/; s/^ls_bg_color=.*/ls_bg_color=2a2a3a/' "$X"
sudo mkdir -p /etc/polkit-1/rules.d
printf '%s\n' 'polkit.addRule(function(action, subject) {' \
  '  if (action.id.indexOf("org.freedesktop.color-manager.") == 0) { return polkit.Result.YES; }' '});' \
  | sudo tee /etc/polkit-1/rules.d/45-allow-colord.rules >/dev/null
sudo systemctl enable xrdp >/dev/null 2>&1
sudo systemctl restart xrdp

# --- 4. Look: requested rice, otherwise keep the active one ---------------------------------
[ -n "$OPT_RICE" ] || OPT_RICE=$(cat "$STATE/current" 2>/dev/null || echo base)
if [ "$OPT_RICE" = "base" ]; then "$BIN/rice" reset; else "$BIN/rice" apply "$OPT_RICE"; fi

if [ "$QUICK" -eq 0 ]; then
  sudo DEBIAN_FRONTEND=noninteractive apt-get autoremove --purge -y >/dev/null
  sudo apt-get clean
fi
[ "$FIREFOX" = 1 ] && { "$WSLD_ROOT/linux/firefox.sh" || echo "[!] Firefox could not be installed (see above)."; }
printf '%s\n%s\n' "$NEW" "$(date -Iseconds)" > "$STATE/installed"
say "WSL Desktop $NEW ready (rice: $(cat "$STATE/current")). Look: rice list / rice apply <name> / rice reset"

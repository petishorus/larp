#!/usr/bin/env bash
# Nakaniwa on WSL (decisions 0014, 0015): everything inside the Arch WSL instance,
# as the normal user (sudo without a password, set by bootstrap-root.sh). naka install runs it;
# by hand, to apply the repository again (safe to re-run):
#   wsl -d LARP-Full-WSL -- bash /mnt/c/.../distros/arch/setup-wsl.sh
# Extensions (decision 0017): the installed ones are kept (naka-ext sync); a fresh instance gets
# the default ones (Ricing). NAKA_EXTENSIONS="ricing …" sets the list; NAKA_EXTENSIONS="" gives
# the Box alone (same desktop, no `rice` command) and removes the others.
# Same desktop as the VM (legacy/vm/setup-arch.sh): Hyprland 0.57 in Lua, the protected base
# box/desktop/hyprland.lua, the Nakaniwa tools and the current rice ("Jade & Tide" the first time).
# Different: no VMware pieces (open-vm-tools, shared folder, autofit, boot menu); Hyprland runs
# headless on the GPU (Mesa d3d12) with a patched aquamarine in /opt/aqp and dxg-dmabuf-shim.so,
# shown on Windows by NakaniwaView.exe through naka-stream (vsock). See docs/wsl-gpu/viewer.md.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
BOX="$REPO/box/linux"   # the common Linux layer: aquamarine patch, naka-stream, bridge
cd ~ || exit 1   # not a folder of Windows: pacman and its hooks want one they can open
say() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[!] %s\033[0m\n' "$*"; }

[ "$(id -u)" -ne 0 ] || { echo "Run as your normal user (bootstrap-root.sh creates it)."; exit 1; }
[ -f /etc/arch-release ] || { echo "This script is for the Arch WSL instance."; exit 1; }
[ -e /dev/dxg ] || { echo "No /dev/dxg: this is not WSL 2 with GPU support."; exit 1; }
# An instance made when Nakaniwa was called LARP gets the new names first (decision 0024)
bash "$BOX/from-larp.sh" || { warn "the instance could not be converted from LARP (see above)"; exit 1; }
say "Guest: $(uname -r), packages of $(cat /etc/naka-archive-date 2>/dev/null || echo '?')"

# The repository's archive date (distros/arch/pins.env) moves when Nakaniwa was re-tested on newer
# packages (docs/MAINTENANCE.md): naka update brings the instance forward to it, never back (an
# instance installed with a later -ArchiveDate keeps its own). NAKA_ARCHIVE=keep skips the move.
# shellcheck source=distros/arch/pins.env
. "$HERE/pins.env"
cur_date=$(cat /etc/naka-archive-date 2>/dev/null || true)
if [ "${NAKA_ARCHIVE:-}" != keep ] && [[ "$cur_date" =~ ^[0-9]{4}/[0-9]{2}/[0-9]{2}$ ]] \
   && [[ "$cur_date" < "$NAKA_ARCHIVE_DATE" ]]; then
  say "Moving the packages from $cur_date to $NAKA_ARCHIVE_DATE (the date Nakaniwa was tested with)"
  printf '# Nakaniwa: pinned (distros/arch/pins.env)\nServer = https://archive.archlinux.org/repos/%s/$repo/os/$arch\n' \
    "$NAKA_ARCHIVE_DATE" | sudo tee /etc/pacman.d/mirrorlist >/dev/null
  # the keyring first: packages of the new date may be signed by keys the old one does not know
  if sudo pacman -Syy --noconfirm --needed archlinux-keyring && sudo pacman -Su --noconfirm; then
    echo "$NAKA_ARCHIVE_DATE" | sudo tee /etc/naka-archive-date >/dev/null
  else
    printf '# Nakaniwa: pinned (distros/arch/pins.env)\nServer = https://archive.archlinux.org/repos/%s/$repo/os/$arch\n' \
      "$cur_date" | sudo tee /etc/pacman.d/mirrorlist >/dev/null
    warn "the move to $NAKA_ARCHIVE_DATE failed: back to $cur_date (naka restore puts the instance back if needed)"
    exit 1
  fi
fi

say "Packages"
# The base only: what the protected base, the Nakaniwa tools and Jade & Tide use (audit 2026-12-05,
# docs/TOOLS.md "The base, package by package"). Ghostty is the terminal, foot the fast one; a
# rice that wants kitty, wofi or hyprpaper gets it from its component or its [packages].
want=(gcc python mesa mesa-utils
      hyprland xdg-desktop-portal-hyprland hyprland-guiutils xdg-user-dirs
      foot waybar swaybg rofi wl-clipboard grim slurp
      inotify-tools jq lua dconf git papirus-icon-theme
      firefox thunar gvfs tumbler gnome-text-editor nwg-look xdg-desktop-portal-gtk mako
      noto-fonts-emoji ttf-nerd-fonts-symbols ghostty libnotify
      hyprpolkitagent cliphist hyprpicker hyprshot adw-gtk-theme capitaine-cursors qt6ct
      inter-font ttf-jetbrains-mono noto-fonts glmark2 fastfetch starship yad
      make pkgconf
      cmake patch hyprwayland-scanner wayland-protocols lz4 curl)   # aquamarine, naka-stream
have=()
for p in "${want[@]}"; do
  if pacman -Si "$p" >/dev/null 2>&1; then have+=("$p"); else warn "not in the repositories: $p"; fi
done
# Before them, a pacman hook: Windows' Start menu keeps Nakaniwa's own icon only (box/linux/start-menu.py)
command -v python3 >/dev/null || sudo pacman -S --noconfirm --needed python >/dev/null
sudo python3 "$BOX/start-menu.py" install --user "$USER" || warn "the Linux apps will show in Windows' Start menu"
sudo pacman -S --noconfirm --needed "${have[@]}" || warn "some packages failed (see above)"
sudo usermod -aG video,render "$USER"
# Packages the base used to install and no longer needs (audit of 2026-12-05): removed once, unless
# the current rice asks for them (its rice.toml names them) or another package depends on them.
# Installed again later by hand (pacman -S <name>), they stay: the marker below is not passed twice.
retired=~/.config/nakaniwa/retired-2026-12-05
if [ ! -e "$retired" ]; then
  cur_id=$(cat ~/.config/nakaniwa/current 2>/dev/null || echo base)
  cur_toml=("$REPO/rices/$cur_id/rice.toml" "$HOME/.config/nakaniwa/rices/$cur_id/rice.toml")
  for p in kitty wofi hyprpaper vulkan-tools mousepad zathura-pdf-mupdf zathura btop; do
    pacman -Qq "$p" >/dev/null 2>&1 || continue
    grep -qsw "$p" "${cur_toml[@]}" && continue
    sudo pacman -Rns --noconfirm "$p" >/dev/null 2>&1 && echo "removed (no longer in the base): $p"
  done
  mkdir -p "${retired%/*}"; touch "$retired"
fi

# The file manager would list WSL's virtual disks (this instance's and those of your other distros)
# as "1.1 TB Volume" devices, which ask for a password that Nakaniwa's user does not have. Without this
# file, apps do not look for disks; pacman does not bring it back.
mon=usr/share/gvfs/remote-volume-monitors/udisks2.monitor
grep -qF "$mon" /etc/pacman.conf || sudo sed -i "/^\[options\]/a # Nakaniwa: no list of WSL's virtual disks in the file manager\nNoExtract = $mon" /etc/pacman.conf
sudo rm -f "/$mon"

say "Patched aquamarine (/opt/aqp)"
# Hyprland's own aquamarine stays as it is; Hyprland is started with LD_LIBRARY_PATH=/opt/aqp/lib.
aqv=$(pacman -Q aquamarine | awk '{ sub(/-[0-9]+$/, "", $2); print $2 }')
# The marker holds the version and the patch's checksum: a changed patch is built again.
mark="$aqv $(sha256sum "$BOX/aquamarine-headless-d3d12.patch" | cut -c1-16)"
if [ "$(cat /opt/aqp/version 2>/dev/null)" = "$mark" ] && [ -e /opt/aqp/lib/libaquamarine.so ]; then
  echo "aquamarine $aqv: already built"
else
  src="$HOME/.cache/naka-aquamarine/aquamarine-$aqv"
  rm -rf "$src"; mkdir -p "${src%/*}"
  git -c advice.detachedHead=false clone -q --depth 1 -b "v$aqv" https://github.com/hyprwm/aquamarine "$src" \
    || { warn "could not download aquamarine $aqv"; exit 1; }
  ( cd "$src" && patch -p1 < "$BOX/aquamarine-headless-d3d12.patch" ) \
    || { warn "the aquamarine patch does not apply to $aqv: rebase box/linux/aquamarine-headless-d3d12.patch"; exit 1; }
  ( cd "$src" && cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/opt/aqp \
      -DCMAKE_INSTALL_LIBDIR=lib >/dev/null && cmake --build build -j"$(nproc)" >/dev/null \
      && sudo cmake --install build >/dev/null ) || { warn "aquamarine build failed"; exit 1; }
  echo "$mark" | sudo tee /opt/aqp/version >/dev/null
  echo "aquamarine $aqv: built with the patch"
fi

say "naka-stream and dxg-dmabuf-shim"
bash "$BOX/build.sh" || { warn "naka-stream build failed"; exit 1; }

say "Nakaniwa tools and rices"
W="$HOME/.local/share/nakaniwa"
FRESH=""; [ -d "$W" ] || FRESH=--fresh   # a fresh instance gets the default extensions
rm -rf "$W.new"; mkdir -p "$W.new/assets"
cp -r "$REPO/box" "$REPO/extensions" "$REPO/rices" "$REPO/docs" "$W.new/" && cp -r "$REPO/assets/wallpapers" "$W.new/assets/" \
    || { warn "could not copy the Nakaniwa tools from $REPO"; exit 1; }
[ -f "$REPO/VERSION" ] && cp "$REPO/VERSION" "$W.new/"
rm -rf "$W"; mv "$W.new" "$W"
chmod +x "$W"/box/desktop/*.sh "$W"/box/desktop/look/*.sh 2>/dev/null
mkdir -p ~/.config/nakaniwa/full ~/.config/nakaniwa/rices ~/.config/hypr ~/.config/kitty ~/.local/bin ~/Pictures
echo full > ~/.config/nakaniwa/engine
cp "$REPO/assets/wallpapers/naka-jade-tide.jpg" ~/Pictures/nakaniwa.jpg 2>/dev/null || warn "wallpaper not found"
# The folders of an Ubuntu home (Documents, Downloads, Pictures…; Screenshots for Print), and the
# file manager's side bar: those folders, then the Windows user folder (kept: the user's own lines).
LANG=C xdg-user-dirs-update 2>/dev/null
# The languages of Settings › Region & Language (record 0018): English (US) by default, as an
# English Ubuntu; the others generated once so a change there needs no password.
need=0
for l in en_US en_GB fr_FR de_DE es_ES it_IT pt_BR; do
  grep -q "^$l.UTF-8 UTF-8" /etc/locale.gen && continue
  sudo sed -i "s/^#[[:space:]]*$l.UTF-8 UTF-8/$l.UTF-8 UTF-8/" /etc/locale.gen
  grep -q "^$l.UTF-8 UTF-8" /etc/locale.gen || echo "$l.UTF-8 UTF-8" | sudo tee -a /etc/locale.gen >/dev/null
  need=1
done
[ "$need" = 1 ] && { sudo locale-gen >/dev/null || warn "locale-gen failed"; }
# The Arch WSL image says C.UTF-8 (dates and sorting of no language): English (US) instead
grep -qv '^LANG=C\.UTF-8$' /etc/locale.conf 2>/dev/null || echo 'LANG=en_US.UTF-8' | sudo tee /etc/locale.conf >/dev/null
mkdir -p ~/Pictures/Screenshots ~/.config/gtk-3.0
bm=~/.config/gtk-3.0/bookmarks; touch "$bm"
# add_bm <folder> <name>: GTK wants an address (file:///…, %20 for a space, %C3%A9 for é)
add_bm() {
  [ -d "$1" ] || return 0
  local uri; uri=$(python3 -c 'import pathlib, sys; print(pathlib.Path(sys.argv[1]).as_uri())' "$1") || return 0
  [ "$uri" = "file://$1" ] || sed -i "\\|^file://$1 $2\$|d" "$bm"   # written without it before 2.6.0
  grep -q "^$uri\( \|\$\)" "$bm" || echo "$uri $2" >> "$bm"
}
for d in Documents Downloads Pictures Music Videos; do add_bm "$HOME/$d" "$d"; done
winhome=$(cd /mnt/c 2>/dev/null && wslpath -u "$(cmd.exe /u /c 'echo %USERPROFILE%' 2>/dev/null | iconv -f UTF-16LE -t UTF-8 | tr -d '\r')" 2>/dev/null)
[ -n "$winhome" ] && add_bm "$winhome" Windows
# "Open a terminal here", on a right click in the file manager: Thunar's own entry asks Xfce which
# terminal to use, and there is none here (an error box). Its untouched file is replaced, yours is kept.
uca=~/.config/Thunar/uca.xml
if [ ! -e "$uca" ] || grep -q '<unique-id>naka-terminal<' "$uca" ||
   { [ "$(grep -c '<action>' "$uca")" = 1 ] && grep -q 'exo-open --working-directory %f --launch TerminalEmulator' "$uca"; }; then
  mkdir -p "${uca%/*}"
  cat > "$uca" <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<actions>
<action>
	<icon>utilities-terminal</icon>
	<name>Open a terminal here</name>
	<name xml:lang="fr">Ouvrir un terminal ici</name>
	<unique-id>naka-terminal</unique-id>
	<command>"$HOME/.local/bin/naka-run" terminal --working-directory=%f</command>
	<description>Nakaniwa's terminal, in this folder</description>
	<description xml:lang="fr">Le terminal de Nakaniwa, dans ce dossier</description>
	<patterns>*</patterns>
	<startup-notify/>
	<directories/>
</action>
</actions>
XML
fi
# The Box's look engine: the default look without any extension (decision 0017, step 4)
install -m 755 "$W/box/desktop/look/naka-look.sh" ~/.local/bin/naka-look
install -m 755 "$W/box/desktop/session.sh" ~/.local/bin/naka-session
install -m 755 "$W/box/desktop/run.sh" ~/.local/bin/naka-run
install -m 755 "$W/box/desktop/terminal.sh" ~/.local/bin/naka-terminal
install -m 755 "$W/box/desktop/menu.sh" ~/.local/bin/naka-menu
install -m 755 "$W/box/desktop/windows.sh" ~/.local/bin/naka-windows
install -m 755 "$W/box/desktop/plugins.sh" ~/.local/bin/naka-plugins
install -m 755 "$W/box/desktop/edges.py" ~/.local/bin/naka-edges
install -m 755 "$W/box/desktop/settings.sh" ~/.local/bin/naka-settings
install -m 755 "$W/box/linux/start-menu.py" ~/.local/bin/naka-start-menu
# 3D programs on the discrete GPU, the desktop on the integrated one (prime-run.sh)
install -m 755 "$W/box/desktop/prime-run.sh" ~/.local/bin/prime-run
# The WSL side of the window: naka-bridge talks to NakaniwaView.exe through naka-stream (title bar
# colors, full screen, clipboard). No naka-autofit / naka-clipboard: naka-stream sets the screen size.
install -m 755 "$BOX/bridge-wsl.sh" ~/.local/bin/naka-bridge
rm -f ~/.local/bin/naka-autofit ~/.local/bin/naka-clipboard
grep -q '.local/bin' ~/.bash_profile 2>/dev/null || echo '[ -d "$HOME/.local/bin" ] && PATH="$HOME/.local/bin:$PATH"' >> ~/.bash_profile
grep -q '.local/bin' ~/.bashrc 2>/dev/null || echo '[ -d "$HOME/.local/bin" ] && PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
mkdir -p ~/.local/share/applications ~/.local/share/icons/hicolor/scalable/apps
cp "$W/box/desktop/icons/naka-settings.svg" ~/.local/share/icons/hicolor/scalable/apps/
# Settings (Ubuntu's Settings app, box/desktop/settings/): in the apps grid and the launcher
printf '[Desktop Entry]
Type=Application
Name=Settings
Name[fr]=Paramètres
Comment=Sound, appearance, keyboard, mouse, night light, system
Comment[fr]=Son, apparence, clavier, souris, éclairage nocturne, système
Icon=naka-settings
Exec=%s/.local/bin/naka-settings
Categories=Settings;System;
Keywords=preferences;control;center;settings;
Keywords[fr]=paramètres;réglages;préférences;
' "$HOME" > ~/.local/share/applications/naka-settings.desktop
# Ghostty's icon (dock, apps grid) starts it through naka-terminal too: same name, icon and id, no
# D-Bus activation (that would start it outside the desktop's environment). A file of your own
# there (without our line) is left alone.
gd=~/.local/share/applications/com.mitchellh.ghostty.desktop
if [ -f /usr/share/applications/com.mitchellh.ghostty.desktop ] && { [ ! -e "$gd" ] || grep -q '^# started through naka-terminal\|^X-Nakaniwa-Kept=' "$gd"; }; then
    sed -e "s|^Exec=[^ ]*ghostty\( --gtk-single-instance=true\)\?|Exec=$HOME/.local/bin/naka-terminal|" \
        -e '/^DBusActivatable=/d' -e '/^NoDisplay=/d' -e '/^X-Nakaniwa-StartMenu=/d' -e '1a # started through naka-terminal by Nakaniwa' \
        /usr/share/applications/com.mitchellh.ghostty.desktop > "$gd"
fi
for app in foot foot-server footclient qv4l2 qvidcap xgps xgpsspeed cmake-gui rofi rofi-theme-selector \
           thunar-bulk-rename thunar-settings qt6ct avahi-discover bssh bvnc lstopo jconsole-java-openjdk \
           jshell-java-openjdk electron uuctl vim; do
    [ -f "/usr/share/applications/$app.desktop" ] || continue
    printf '[Desktop Entry]\nType=Application\nName=%s\nHidden=true\n# hidden from the launcher by Nakaniwa\n' "$app" \
        > ~/.local/share/applications/"$app.desktop"
done
~/.local/bin/naka-start-menu sync || warn "naka-start-menu failed: some apps may be missing from Nakaniwa's grid"
if ~/.local/bin/naka-plugins current; then
    echo "title bars: already built for this Hyprland"
else
    ~/.local/bin/naka-plugins build || warn "the title bars could not be built: naka-plugins build"
fi
mkdir -p ~/.config/ghostty
cp "$W/box/desktop/ghostty.conf" ~/.config/ghostty/config
touch ~/.config/nakaniwa/full/ghostty.conf
ln -sfn ~/.config/nakaniwa/full/ghostty.conf ~/.config/ghostty/naka-rice
mkdir -p ~/.config/foot
cp "$W/box/desktop/foot.ini" ~/.config/foot/foot.ini
touch ~/.config/nakaniwa/full/foot.ini
ln -sfn ~/.config/nakaniwa/full/foot.ini ~/.config/foot/naka-rice.ini
cp "$W/box/desktop/hyprland.lua" ~/.config/hypr/hyprland.lua
cp "$W/box/desktop/kitty.conf" ~/.config/kitty/kitty.conf
touch ~/.config/nakaniwa/full/kitty.conf
ln -sfn ~/.config/nakaniwa/full/kitty.conf ~/.config/kitty/naka-rice.conf
# Your settings (the Settings app writes there). The keyboard layout is not one of them: the viewer
# sends key positions through naka-stream's virtual keyboard, whose keymap is the layout Windows
# uses (or the one chosen in Settings > Keyboard); Hyprland's kb_layout does not apply to it.
[ -f ~/.config/nakaniwa/full/settings.lua ] || \
    echo "-- Your settings for Nakaniwa (kept when rices change). Hyprland reloads on save." > ~/.config/nakaniwa/full/settings.lua
grep -q 'nakaniwa/shell.sh' ~/.bashrc 2>/dev/null || \
    echo '[ -f "$HOME/.config/nakaniwa/shell.sh" ] && . "$HOME/.config/nakaniwa/shell.sh"   # prompt of the rice' >> ~/.bashrc

say "Extensions (naka-ext, extension contract v0)"
install -m 755 "$W/box/linux/naka-ext.py" ~/.local/bin/naka-ext
# shellcheck disable=SC2086
~/.local/bin/naka-ext sync $FRESH || warn "the extensions could not all be installed: naka-ext list"

bash "$BOX/from-larp.sh" --links   # the old names of the commands, for older rices

say "The look"
# The current rice if Ricing is there and it applies, else the Box's default look "Jade & Tide"
cur=$(cat ~/.config/nakaniwa/current 2>/dev/null || echo base)
if [ "$cur" = base ] || [ ! -x ~/.local/bin/rice ] || ! ~/.local/bin/rice apply "$cur"; then
  ~/.local/bin/naka-look base || warn "the default look could not be applied (~/.cache/nakaniwa/look.log)"
fi
bash "$BOX/from-larp.sh" --links   # the look's own commands too (naka-notify, naka-control)
~/.local/bin/naka-plugins load >/dev/null 2>&1 && echo "title bars: loaded"

# Settings' block of settings.lua written again from settings.env: 2.4.0 could write hyprctl's
# "HYPRLAND_INSTANCE_SIGNATURE not set!" there as the keyboard layout (Hyprland's red error bar)
~/.local/bin/naka-settings refresh >/dev/null 2>&1 || true
# Nakaniwa's language, chosen in Nakaniwa Setup (naka install|update -Language): as Settings › Region & Language
if [ -n "${NAKA_LANGUAGE:-}" ]; then
  ~/.local/bin/naka-settings set language "$NAKA_LANGUAGE" >/dev/null 2>&1 \
    && echo "language: $NAKA_LANGUAGE" || warn "the language $NAKA_LANGUAGE could not be set (Settings › Region & Language)"
fi

say "Graphics"
GALLIUM_DRIVER=d3d12 eglinfo -B -p surfaceless 2>/dev/null | grep -m1 'OpenGL ES profile renderer' || warn "eglinfo: no d3d12 renderer"
Hyprland --version | head -1

say "Done"
echo "The window: \"Nakaniwa\" on the Windows Desktop and in the Start menu (built by naka install, or naka window)."

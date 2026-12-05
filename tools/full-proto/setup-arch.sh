#!/usr/bin/env bash
# LARP Full prototype, Arch Linux guest — run INSIDE the VMware VM as your normal user (sudo used):
#   sudo mkdir -p /mnt/hgfs && sudo vmhgfs-fuse .host:/ /mnt/hgfs -o allow_other
#   bash /mnt/hgfs/larp/tools/full-proto/setup-arch.sh
# Installs Hyprland, niri and a few tools from Arch's own repositories (no compiling), writes the
# Jade & Tide test configs and the larp-full / larp-niri launchers. Safe to re-run. See decision 0009.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
say() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[!] %s\033[0m\n' "$*"; }

[ "$(id -u)" -ne 0 ] || { echo "Run as your normal user (sudo is used when needed)."; exit 1; }
[ -f /etc/arch-release ] || { echo "This script is for Arch Linux (use setup.sh on Ubuntu)."; exit 1; }
say "Guest: $(uname -r)"

say "Packages"
sudo pacman -Syu --noconfirm --needed archlinux-keyring >/dev/null || warn "system update failed"
want=(gcc python efibootmgr open-vm-tools gtkmm3 mesa mesa-utils vulkan-tools
      hyprland hyprpaper xdg-desktop-portal-hyprland hyprland-guiutils
      niri xwayland-satellite
      kitty foot waybar swaybg wofi rofi wl-clipboard grim slurp
      inotify-tools jq lua dconf git papirus-icon-theme
      firefox thunar gvfs tumbler mousepad nwg-look xdg-desktop-portal-gtk mako
      noto-fonts-emoji ttf-nerd-fonts-symbols ghostty libnotify
      hyprpolkitagent cliphist hyprpicker hyprshot adw-gtk-theme capitaine-cursors qt6ct
      inter-font ttf-jetbrains-mono noto-fonts glmark2 fastfetch starship yad
      make pkgconf)                      # make, pkgconf: the title bars plugin (larp-plugins build)
have=()
for p in "${want[@]}"; do
  if pacman -Si "$p" >/dev/null 2>&1; then have+=("$p"); else warn "not in the repositories: $p"; fi
done
sudo pacman -S --noconfirm --needed "${have[@]}" || warn "some packages failed (see above)"
sudo systemctl enable --now vmtoolsd.service vmware-vmblock-fuse.service 2>/dev/null || warn "open-vm-tools services"
sudo usermod -aG video,render,input "$USER"

say "Shared folder at boot"
# A service runs vmhgfs-fuse at boot, after VMware Tools (the command that works by hand). The fstab
# routes failed: too early at boot, then "No such device" (no mount.fuse helper for this type).
if grep -q vmhgfs-fuse /etc/fstab; then
  sudo sed -i '/vmhgfs-fuse/d' /etc/fstab
  sudo systemctl daemon-reload   # the old automount goes away at the next boot (this script may run from it)
fi
sudo mkdir -p /mnt/hgfs
sudo tee /etc/systemd/system/larp-hgfs.service >/dev/null <<'UNIT'
[Unit]
Description=LARP Full: VMware shared folders at /mnt/hgfs
After=vmtoolsd.service
Wants=vmtoolsd.service

[Service]
Type=simple
ExecStart=/bin/sh -c 'mountpoint -q /mnt/hgfs || exec /usr/bin/vmhgfs-fuse .host:/ /mnt/hgfs -o allow_other -f'
Restart=on-failure
RestartSec=2

[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable larp-hgfs.service
mountpoint -q /mnt/hgfs || sudo systemctl start larp-hgfs.service

say "Config"
# The guest follows the VMware window size (with View > Autosize > Autofit guest): open-vm-tools
# passes each size to the kernel through its resolutionKMS plugin, off by default on Arch.
sudo mkdir -p /etc/vmware-tools
if ! grep -q '^\[resolutionKMS\]' /etc/vmware-tools/tools.conf 2>/dev/null; then
    printf '[resolutionKMS]\nenable=true\n' | sudo tee -a /etc/vmware-tools/tools.conf >/dev/null
    sudo systemctl restart vmtoolsd
fi

mkdir -p ~/.config/hypr ~/.config/niri ~/.config/kitty ~/.local/bin ~/Pictures
sed "s|/home/USER|$HOME|" "$HERE/niri.kdl" > ~/.config/niri/config.kdl
cp "$REPO/assets/wallpapers/larp-jade-tide.jpg" ~/Pictures/larp.jpg 2>/dev/null || warn "wallpaper not found"
cp "$HERE/report.sh" ~/.local/bin/larp-report && chmod +x ~/.local/bin/larp-report
cp "$HERE/autofit.sh" ~/.local/bin/larp-autofit && chmod +x ~/.local/bin/larp-autofit
cp "$HERE/clipboard.sh" ~/.local/bin/larp-clipboard && chmod +x ~/.local/bin/larp-clipboard
cp "$HERE/bridge.py" ~/.local/bin/larp-bridge && chmod +x ~/.local/bin/larp-bridge
mkdir -p ~/.local/lib
gcc -shared -fPIC -O2 -I/usr/include/libdrm -o ~/.local/lib/drmclose-shim.so "$HERE/drmclose-shim.c" -ldl -ldrm \
    || { warn "could not build drmclose-shim: Hyprland would leak GPU memory, stopping"; exit 1; }
cat > ~/.local/bin/larp-full <<'EOF'
#!/bin/sh
# Hyprland from the console (tty); log in ~/hyprland.log. The preload works around Hyprland
# rejecting GPU client buffers on vmwgfx (see drmclose-shim.c).
cd ~ || exit 1
[ -f "$HOME/.local/lib/drmclose-shim.so" ] && export LD_PRELOAD="$HOME/.local/lib/drmclose-shim.so"
hypr=Hyprland; command -v start-hyprland >/dev/null && hypr=start-hyprland
"$hypr" > ~/hyprland.log 2>&1
# Tell the LARP Full window (Windows) that the desktop is gone; larp-autofit set it ready.
vmware-rpctool "info-set guestinfo.larp.ready 0" >/dev/null 2>&1
EOF
cat > ~/.local/bin/larp-niri <<'EOF'
#!/bin/sh
# niri from the console (tty), for comparison; log in ~/niri.log
cd ~ || exit 1
exec niri > ~/niri.log 2>&1
EOF
chmod +x ~/.local/bin/larp-full ~/.local/bin/larp-niri
grep -q '.local/bin' ~/.bash_profile 2>/dev/null || echo '[ -d "$HOME/.local/bin" ] && PATH="$HOME/.local/bin:$PATH"' >> ~/.bash_profile

# Straight into Hyprland: the VM console (tty1) logs this user in and starts larp-full; leaving
# Hyprland (Super+M) gives the shell back. SSH logins are unaffected. Opt out: LARP_NO_AUTOSTART=1
# in the environment, or remove the drop-in below.
if [ "${LARP_NO_AUTOSTART:-0}" != 1 ]; then
    sudo mkdir -p /etc/systemd/system/getty@tty1.service.d
    printf '[Service]\nExecStart=\nExecStart=-/sbin/agetty -o "-p -f -- \\\\u" --noclear --autologin %s %%I $TERM\n' "$USER" \
        | sudo tee /etc/systemd/system/getty@tty1.service.d/autologin.conf >/dev/null
    sudo systemctl daemon-reload
    # The desktop comes back if Hyprland stops (Super+M, crash): the LARP Full window would
    # otherwise wait on a text console. Shell on tty1: touch ~/.larp-no-autostart, then Super+M.
    sed -i '/# larp-full autostart/,/^fi$/d' ~/.bash_profile 2>/dev/null || true
    cat >> ~/.bash_profile <<'EOF'
# larp-full autostart (LARP Full prototype)
if [ -z "$WAYLAND_DISPLAY" ] && [ "$(tty)" = /dev/tty1 ]; then
    while [ ! -e "$HOME/.larp-no-autostart" ]; do "$HOME/.local/bin/larp-full"; sleep 1; done
fi
EOF
fi

say "LARP tools and rices (decision 0013)"
# The rice command and its tooling, as on LARP Lite (~/.local/share/wsl-desktop), with the LARP Full
# engine: a protected Hyprland base that loads the rice, and the rice's programs (larp-session).
W="$HOME/.local/share/wsl-desktop"
rm -rf "$W.new"; mkdir -p "$W.new/assets"
cp -r "$REPO/linux" "$REPO/rices" "$REPO/docs" "$W.new/" && cp -r "$REPO/assets/wallpapers" "$W.new/assets/" \
    || { warn "could not copy the LARP tools from $REPO"; exit 1; }
[ -f "$REPO/VERSION" ] && cp "$REPO/VERSION" "$W.new/"
rm -rf "$W"; mv "$W.new" "$W"
chmod +x "$W/linux/rice" "$W"/linux/*.sh "$W"/linux/*.py "$W"/linux/full/*.sh 2>/dev/null
mkdir -p ~/.config/wsl-desktop/full ~/.config/wsl-desktop/rices
echo full > ~/.config/wsl-desktop/engine
ln -sfn "$W/linux/rice" ~/.local/bin/rice
install -m 755 "$W/linux/full/session.sh" ~/.local/bin/larp-session
install -m 755 "$W/linux/full/run.sh" ~/.local/bin/larp-run
install -m 755 "$W/linux/full/menu.sh" ~/.local/bin/larp-menu
install -m 755 "$W/linux/full/windows.sh" ~/.local/bin/larp-windows
install -m 755 "$W/linux/full/plugins.sh" ~/.local/bin/larp-plugins
install -m 755 "$W/linux/full/edges.py" ~/.local/bin/larp-edges
# The app launcher shows apps, not the helpers that come with them (servers, test tools, settings
# reached from elsewhere): hidden by a local copy of their entry (delete it to show one again)
mkdir -p ~/.local/share/applications
for app in foot foot-server footclient qv4l2 qvidcap xgps xgpsspeed cmake-gui rofi rofi-theme-selector \
           thunar-bulk-rename thunar-settings qt6ct avahi-discover bssh bvnc lstopo jconsole-java-openjdk \
           jshell-java-openjdk electron uuctl vim; do
    [ -f "/usr/share/applications/$app.desktop" ] || continue
    printf '[Desktop Entry]\nType=Application\nName=%s\nHidden=true\n# hidden from the launcher by LARP\n' "$app" \
        > ~/.local/share/applications/"$app.desktop"
done
# Title bars of the windows (hyprbars), built for this Hyprland: about 20 s, then kept until the
# next Hyprland update (larp-plugins load builds it again then)
if [ "$(cat ~/.local/lib/larp/hyprbars.version 2>/dev/null)" = "$(pacman -Q hyprland | awk '{ sub(/-[0-9]+$/, "", $2); print $2 }')" ]; then
    echo "title bars: already built for this Hyprland"
else
    ~/.local/bin/larp-plugins build || warn "the title bars could not be built: larp-plugins build"
fi
mkdir -p ~/.config/ghostty
cp "$W/linux/full/ghostty.conf" ~/.config/ghostty/config
touch ~/.config/wsl-desktop/full/ghostty.conf
ln -sfn ~/.config/wsl-desktop/full/ghostty.conf ~/.config/ghostty/larp-rice
mkdir -p ~/.config/foot
cp "$W/linux/full/foot.ini" ~/.config/foot/foot.ini
touch ~/.config/wsl-desktop/full/foot.ini
ln -sfn ~/.config/wsl-desktop/full/foot.ini ~/.config/foot/larp-rice.ini
cp "$W/linux/full/hyprland.lua" ~/.config/hypr/hyprland.lua
cp "$W/linux/full/kitty.conf" ~/.config/kitty/kitty.conf
touch ~/.config/wsl-desktop/full/kitty.conf
ln -sfn ~/.config/wsl-desktop/full/kitty.conf ~/.config/kitty/larp-rice.conf
# The waybar config the prototype wrote: now it comes from the rice (linked from its folder)
[ -d ~/.config/waybar ] && [ ! -L ~/.config/waybar ] && rm -rf ~/.config/waybar
# Your settings (not the rice's): the keyboard layout, from the console layout chosen at install
if [ ! -f ~/.config/wsl-desktop/full/settings.lua ]; then
    km=$(sed -n 's/^KEYMAP=//p' /etc/vconsole.conf 2>/dev/null | tr -d '"')
    case "$km" in
        fr*latin*|fr) kb=fr; var="" ;; fr_CH*) kb=ch; var=fr ;; de_CH*) kb=ch; var="" ;; de*) kb=de; var="" ;;
        be*) kb=be; var="" ;; uk) kb=gb; var="" ;; es*) kb=es; var="" ;; it*) kb=it; var="" ;;
        pt*) kb=pt; var="" ;; br*) kb=br; var="" ;; nl*) kb=nl; var="" ;; cf) kb=ca; var=fr ;; *) kb=us; var="" ;;
    esac
    {
        echo "-- Your settings for LARP Full (kept when rices change). Hyprland reloads on save."
        echo "hl.config({ input = { kb_layout = \"$kb\", kb_variant = \"$var\" } })"
    } > ~/.config/wsl-desktop/full/settings.lua
    echo "keyboard layout: $kb${var:+ ($var)}  (~/.config/wsl-desktop/full/settings.lua)"
fi
grep -q 'wsl-desktop/shell.sh' ~/.bashrc 2>/dev/null || \
    echo '[ -f "$HOME/.config/wsl-desktop/shell.sh" ] && . "$HOME/.config/wsl-desktop/shell.sh"   # prompt of the rice' >> ~/.bashrc
# Before rices, the prototype config started waybar and swaybg itself: those copies would stay on
# screen next to the rice's (larp-session tracks only its own).
if [ ! -f ~/.cache/wsl-desktop/full/pids ]; then
    pkill -u "$USER" -x waybar 2>/dev/null; pkill -u "$USER" -x swaybg 2>/dev/null
fi
# The current rice again (base the first time): its settings are rebuilt for this version
cur=$(cat ~/.config/wsl-desktop/current 2>/dev/null || echo base)
if [ "$cur" = base ] || ! bash "$W/linux/rice" apply "$cur"; then bash "$W/linux/rice" reset || warn "the default look could not be applied (rice log)"; fi
# The title bars now, when the desktop runs (else at its next start)
~/.local/bin/larp-plugins load >/dev/null 2>&1 && echo "title bars: loaded"

say "Boot menu"
# No menu wait at boot: LARP Full shows the desktop as soon as the guest is up. The EFI partition is
# often readable by root only, hence sudo test.
boot_done=0
for conf in /boot/loader/loader.conf /efi/loader/loader.conf /boot/efi/loader/loader.conf; do
    sudo test -f "$conf" || continue
    if sudo grep -q '^timeout' "$conf"; then sudo sed -i 's/^timeout.*/timeout 0/' "$conf"
    else echo 'timeout 0' | sudo tee -a "$conf" >/dev/null; fi
    echo "systemd-boot ($conf): timeout 0"; boot_done=1
done
for conf in /boot/limine.conf /boot/limine/limine.conf /efi/limine.conf /boot/EFI/limine/limine.conf \
            /efi/EFI/limine/limine.conf /boot/efi/EFI/limine/limine.conf; do
    sudo test -f "$conf" || continue
    if sudo grep -q '^timeout:' "$conf"; then sudo sed -i 's/^timeout:.*/timeout: 0/' "$conf"
    else sudo sed -i '1i timeout: 0' "$conf"; fi
    echo "Limine ($conf): timeout 0"; boot_done=1
done
if [ -f /etc/default/grub ]; then
    sudo sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=0/; s/^GRUB_TIMEOUT_STYLE=.*/GRUB_TIMEOUT_STYLE=hidden/' /etc/default/grub
    grep -q '^GRUB_TIMEOUT_STYLE=' /etc/default/grub || echo 'GRUB_TIMEOUT_STYLE=hidden' | sudo tee -a /etc/default/grub >/dev/null
    sudo grub-mkconfig -o /boot/grub/grub.cfg >/dev/null 2>&1 && echo "GRUB: timeout 0" || warn "grub-mkconfig failed"
    boot_done=1
fi
# The firmware tries its boot entries in order (network boot first can cost seconds): the entry
# that booted this system goes first.
if command -v efibootmgr >/dev/null && [ -d /sys/firmware/efi ]; then
    cur=$(sudo efibootmgr | awk '/^BootCurrent/{print $2}')
    order=$(sudo efibootmgr | awk '/^BootOrder/{print $2}')
    if [ -n "$cur" ] && [ "${order%%,*}" != "$cur" ]; then
        rest=$(echo "$order" | tr ',' '\n' | grep -v "^$cur$" | paste -sd, -)
        sudo efibootmgr -q -o "$cur${rest:+,$rest}" && echo "EFI boot order: $cur first (was $order)"
    else
        echo "EFI boot order: $order (current entry $cur already first)"
    fi
fi
if [ "$boot_done" = 0 ]; then
    warn "boot loader not found; what the firmware sees:"
    sudo bootctl status 2>/dev/null | grep -E 'Firmware|Product|Current Boot|loader.conf' || true
    sudo efibootmgr 2>/dev/null | head -n 8 || true
fi

say "Graphics"
echo "vmwgfx: $(modinfo -F version vmwgfx 2>/dev/null || echo '?')"
ls /dev/dri/ 2>/dev/null || warn "no /dev/dri: enable 3D acceleration in the VM settings"
command -v Hyprland >/dev/null && Hyprland --version | head -1
command -v niri >/dev/null && niri --version

say "Done"
echo "Reboot the VM (sudo reboot): it opens straight into Hyprland. Niri: larp-niri from a console."
echo "Keep VMware's View > Autosize > Autofit Guest ON (larp-autofit follows the window)."

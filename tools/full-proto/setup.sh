#!/usr/bin/env bash
# LARP Full prototype — run INSIDE the VMware guest (Ubuntu Server 26.04), as your normal user:
#   sudo mkdir -p /mnt/hgfs && sudo vmhgfs-fuse .host:/ /mnt/hgfs -o allow_other
#   bash /mnt/hgfs/larp/tools/full-proto/setup.sh
# Installs Hyprland and a few tools, writes a test config (blur, shadows, animations, Jade & Tide
# wallpaper) and the `larp-full` launcher. Safe to re-run. Decision record: docs/decisions/0009.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
say() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[!] %s\033[0m\n' "$*"; }

[ "$(id -u)" -ne 0 ] || { echo "Run as your normal user (sudo is used when needed)."; exit 1; }
. /etc/os-release
say "Guest: $PRETTY_NAME, kernel $(uname -r)"

say "Packages"
# niri is not in Ubuntu's own archive: its documented source for Ubuntu 25.10+ is a third-party PPA
if ! apt-cache show niri >/dev/null 2>&1; then
  sudo add-apt-repository -y ppa:avengemedia/danklinux >/dev/null 2>&1 || warn "could not add the niri PPA"
fi
sudo apt-get update -qq
want=(open-vm-tools open-vm-tools-desktop hyprland hyprland-guiutils niri kitty waybar swaybg wofi wl-clipboard
      mesa-utils mesa-utils-bin vulkan-tools glmark2-es2-wayland glmark2-wayland
      fonts-inter fonts-jetbrains-mono xdg-desktop-portal-hyprland grim fastfetch)
have=()
for p in "${want[@]}"; do
  if apt-cache show "$p" >/dev/null 2>&1; then have+=("$p"); else warn "not in $VERSION_CODENAME: $p"; fi
done
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${have[@]}" || warn "some packages failed (see above)"
sudo usermod -aG video,render "$USER"

say "Config"
mkdir -p ~/.config/hypr ~/.config/waybar ~/.config/kitty ~/.local/bin ~/Pictures
cp "$HERE/hyprland.conf" ~/.config/hypr/hyprland.conf
mkdir -p ~/.config/niri && sed "s|/home/USER|$HOME|" "$HERE/niri.kdl" > ~/.config/niri/config.kdl
cp "$REPO/linux/full/base/assets/waybar/config.jsonc" ~/.config/waybar/config.jsonc
cp "$REPO/linux/full/base/assets/waybar/style.css" ~/.config/waybar/style.css
grep -v "^include" "$REPO/linux/full/kitty.conf" > ~/.config/kitty/kitty.conf
cp "$REPO/assets/wallpapers/larp-jade-tide.jpg" ~/Pictures/larp.jpg 2>/dev/null || warn "wallpaper not found"
cp "$HERE/report.sh" ~/.local/bin/larp-report && chmod +x ~/.local/bin/larp-report
cat > ~/.local/bin/larp-full <<'EOF'
#!/bin/sh
# Starts Hyprland from the console (tty1) and keeps its log in ~/hyprland.log
# (start-hyprland is Hyprland's recommended launcher; plain Hyprland if it is missing)
cd ~ || exit 1
if command -v start-hyprland >/dev/null; then exec start-hyprland > ~/hyprland.log 2>&1; fi
exec Hyprland > ~/hyprland.log 2>&1
EOF
chmod +x ~/.local/bin/larp-full
cat > ~/.local/bin/larp-niri <<'EOF'
#!/bin/sh
# Starts niri from the console (tty1), log in ~/niri.log, for comparison with Hyprland
cd ~ || exit 1
exec niri > ~/niri.log 2>&1
EOF
chmod +x ~/.local/bin/larp-niri
grep -q 'larp-full' ~/.profile 2>/dev/null || cat >> ~/.profile <<'EOF'

# LARP Full prototype: ~/.local/bin in PATH; type larp-full on tty1 to start Hyprland
[ -d "$HOME/.local/bin" ] && PATH="$HOME/.local/bin:$PATH"
EOF

say "Graphics driver"
echo "vmwgfx module version: $(modinfo -F version vmwgfx 2>/dev/null || echo '?')  (2.20 or later needed for OpenGL 4.3)"
ls -l /dev/dri/ 2>/dev/null || warn "no /dev/dri: is 3D acceleration enabled in the VM settings?"

say "Done"
echo "Log out and in again (groups), then on the console type:  larp-full   (Hyprland)"
echo "                                          or, to compare:  larp-niri   (niri)"
echo "Inside Hyprland: Super+Enter terminal, Super+D launcher, Super+Q close, Super+M quit."
echo "Then run larp-report in a terminal and paste the result to Claude."

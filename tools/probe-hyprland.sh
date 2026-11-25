#!/usr/bin/env bash
# WSL Desktop — Hyprland probe (experimental, read-mostly).
# Run inside a FRESH, throwaway Ubuntu 26.04 instance (never your daily distro):
#   bash /mnt/c/Users/<you>/Projets/wsl-desktop-larp/tools/probe-hyprland.sh
# It installs hyprland + kitty + mesa-utils, then tries to start Hyprland nested
# in WSLg for 20 seconds and writes a report to ~/hypr-probe.txt.
set -u
out=~/hypr-probe.txt
: >"$out"
say() { printf '%s\n' "$*" | tee -a "$out"; }

say "== system"
grep PRETTY_NAME /etc/os-release | tee -a "$out"
uname -r | tee -a "$out"
wsl.exe --version 2>/dev/null | tr -d '\r' | head -3 | tee -a "$out"

say "== gpu devices"
ls -l /dev/dxg /dev/dri 2>&1 | tee -a "$out"

say "== packages"
sudo apt-get update -qq
sudo apt-get install -y -qq hyprland kitty mesa-utils >/dev/null 2>&1 \
  && say "installed: $(dpkg-query -W -f='${Version}' hyprland)" \
  || say "INSTALL FAILED"

say "== opengl renderer (WSLg)"
glxinfo -B 2>&1 | grep -E "renderer|version string" | tee -a "$out"

say "== wayland socket"
echo "WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-unset} XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-unset}" | tee -a "$out"

say "== nested Hyprland, 20 s (a window should open: try Super+Q for a terminal)"
cfg=$(mktemp -d)/hyprland.conf
cat >"$cfg" <<'EOF'
monitor=,1600x900,auto,1
exec-once = kitty
bind = SUPER, Q, exec, kitty
decoration { rounding = 12
  blur { enabled = true
    size = 6 } }
animations { enabled = true }
EOF
timeout 20 Hyprland -c "$cfg" >/tmp/hypr-run.log 2>&1
say "exit code: $? (124 = still running after 20 s = it started)"
grep -iE "error|fail|backend|renderer|egl|gpu|drm" /tmp/hypr-run.log | head -40 | tee -a "$out"

say "== done: send ~/hypr-probe.txt (or a photo of the window) to Claude"

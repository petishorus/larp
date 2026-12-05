#!/usr/bin/env bash
# LARP Full prototype — measurements, run in a terminal INSIDE Hyprland (installed as larp-report).
# Paste the whole output to Claude. Takes about 1 minute (glmark2 runs in a window).
set -u
line() { printf '\n----- %s -----\n' "$*"; }
line "System"
. /etc/os-release; echo "$PRETTY_NAME, kernel $(uname -r)"
echo "CPUs: $(nproc), RAM: $(free -h | awk '/Mem:/{print $2}')"
if [ -n "${NIRI_SOCKET:-}" ]; then echo "compositor: niri $(niri --version 2>/dev/null)"; LOG=~/niri.log; else echo "compositor: Hyprland"; hyprctl version 2>/dev/null | head -3; LOG=~/hyprland.log; fi
echo "vmwgfx: $(modinfo -F version vmwgfx 2>/dev/null)"
line "Renderer"
grep -iE "renderer|GL_VERSION|vendor|EGL|gpu|drm" "$LOG" 2>/dev/null | head -15
command -v eglinfo >/dev/null && eglinfo -B 2>/dev/null | grep -iE "renderer|version" | head -8
command -v vulkaninfo >/dev/null && vulkaninfo --summary 2>/dev/null | grep -iE "deviceName|driverName" | head -4
line "Screen"
hyprctl monitors 2>/dev/null | grep -E "Monitor|@|scale"; niri msg outputs 2>/dev/null | head -6
line "VMware tools"
systemctl is-active open-vm-tools 2>/dev/null; pgrep -a vmtoolsd | head -3
echo "clipboard: copy a text in Windows, then this prints it:"; timeout 2 wl-paste 2>/dev/null | head -c 200; echo
mount | grep -E "hgfs|vmhgfs" || echo "shared folder: not mounted"
line "Benchmark (glmark2, ~40 s)"
gm=$(command -v glmark2-es2-wayland || command -v glmark2-wayland || true)
if [ -n "$gm" ]; then
  "$gm" -s 1280x720 -b build:use-vbo=true -b texture -b shading:shading=phong -b effect2d \
       -b refract -b terrain 2>&1 | grep -E "FPS|Score|Renderer|Version" | tail -12
else echo "glmark2 not installed"; fi
line "Compositor errors"
grep -iE "error|fail|warn" "$LOG" 2>/dev/null | grep -viE "xwayland" | head -20

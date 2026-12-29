#!/usr/bin/env bash
# Nakaniwa — Hyprland probe 2/4 (throwaway Ubuntu 26.04 instance only). Why: docs/decisions/0008-hyprland-on-wsl.md
# Gathers what the GPU stack looks like and tries Hyprland with several settings.
# Report: ~/hypr-probe2.txt
set -u
out=~/hypr-probe2.txt; : >"$out"
say() { printf '%s\n' "$*" | tee -a "$out"; }
run() { say "\$ $*"; bash -c "$*" 2>&1 | tee -a "$out"; }

say "== groups (need video + render for /dev/dri)"
run 'id'
if ! id -nG | grep -qw render || ! id -nG | grep -qw video; then
  sudo usermod -aG video,render "$USER"
  say "ADDED to video,render. Close this terminal, in PowerShell run:  wsl --terminate Hypr-Test"
  say "then open Hypr-Test again and run this script again."
  exit 0
fi

say "== DRM devices and drivers"
for c in /sys/class/drm/card* /sys/class/drm/renderD*; do
  [ -e "$c" ] || continue
  say "$c -> driver: $(basename "$(readlink -f "$c/device/driver" 2>/dev/null)" 2>/dev/null)"
  grep -h -E "DRIVER|PCI_ID|MODALIAS" "$c/device/uevent" 2>/dev/null | tee -a "$out"
done
run 'ls /sys/class/drm/'
run 'cat /sys/class/drm/card0-*/status 2>/dev/null; ls /sys/class/drm/card0/ | head -30'
run 'ls -l /usr/lib/wsl/lib/ 2>/dev/null | head'
run 'dmesg 2>/dev/null | grep -iE "dxg|drm|vgem|virtio|gpu" | tail -15 || sudo dmesg | grep -iE "dxg|drm|gpu" | tail -15'

say "== OpenGL / Vulkan / EGL"
sudo apt-get install -y -qq mesa-utils vulkan-tools libgl1-mesa-dri mesa-vulkan-drivers >/dev/null 2>&1
run 'glxinfo -B | grep -E "renderer|vendor"'
run 'GALLIUM_DRIVER=d3d12 glxinfo -B | grep -E "renderer|vendor"'
run 'eglinfo -B 2>/dev/null | grep -iE "platform|renderer|vendor" | head -20'
run 'vulkaninfo --summary 2>/dev/null | grep -E "deviceName|driverName|apiVersion" | head'

cfg=$(mktemp -d)/hyprland.conf
cat >"$cfg" <<'EOF'
monitor=,1600x900,auto,1
exec-once = kitty
debug { disable_logs = false }
EOF
try() {   # try <label> <env…>
  local label=$1; shift
  say "== Hyprland: $label"
  rm -rf "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/hypr"
  env "$@" AQ_TRACE=1 HYPRLAND_TRACE=1 timeout 15 Hyprland -c "$cfg" >/tmp/h.log 2>&1
  local rc=$?
  say "exit $rc  (124 = it was still running = it STARTED)"
  local log; log=$(ls -t "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"/hypr/*/hyprland.log 2>/dev/null | head -1)
  { grep -iE "error|fail|backend|aquamarine|drm|egl|gbm|render|wayland|allocator" "${log:-/tmp/h.log}" | head -40; tail -5 /tmp/h.log; } | tee -a "$out"
}
try "default (nested in WSLg)"
try "GPU forced (d3d12)" GALLIUM_DRIVER=d3d12 MESA_D3D12_DEFAULT_ADAPTER_NAME=
try "render node renderD128" AQ_DRM_DEVICES=/dev/dri/renderD128
try "card0 + d3d12" AQ_DRM_DEVICES=/dev/dri/card0 GALLIUM_DRIVER=d3d12
try "software allowed" AQ_NO_MODIFIERS=1 WLR_RENDERER_ALLOW_SOFTWARE=1 LIBGL_ALWAYS_SOFTWARE=1

say "== done: send ~/hypr-probe2.txt to Claude"
echo; echo "Report: ~/hypr-probe2.txt"

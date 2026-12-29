#!/usr/bin/env bash
# Nakaniwa — Hyprland probe 4/4 (throwaway Ubuntu 26.04 instance only). Usage: probe4.sh [report folder]
set -u
B=${1:-$HOME}
out=$B/hypr-probe4.txt; : >"$out"
say() { printf '%s\n' "$*" | tee -a "$out"; }

say "== 1. Hyprland inside Weston (software), FULL log"
pkill -x weston 2>/dev/null; sleep 1
weston --backend=x11 --renderer=gl --width=1600 --height=900 --socket=wl-nest >/tmp/weston.log 2>&1 &
sleep 4
WAYLAND_DISPLAY=wl-nest wayland-info 2>/dev/null | grep -A12 zwp_linux_dmabuf_v1 | head -20 | tee -a "$out"
cfg=$(mktemp -d)/hyprland.conf
printf 'monitor=,1600x900,auto,1\nexec-once = kitty\ndebug {\n  disable_logs = false\n}\n' >"$cfg"
rm -rf "$XDG_RUNTIME_DIR/hypr"
AQ_TRACE=1 WAYLAND_DISPLAY=wl-nest timeout 20 Hyprland -c "$cfg" >/tmp/h.log 2>&1
say "exit $?"
log=$(ls -t "$XDG_RUNTIME_DIR"/hypr/*/hyprland.log 2>/dev/null | head -1)
cp "${log:-/tmp/h.log}" "$B/hyprland-full.log" 2>/dev/null; cp /tmp/h.log "$B/hyprland-stdout.log"
grep -iE "aquamarine|wayland|dmabuf|drm|gbm|alloc|render|fail|error|cannot|could not" "${log:-/tmp/h.log}" | grep -v hookSystem | tail -40 | tee -a "$out"
pkill -x weston 2>/dev/null

say ""; say "== 2. Kernel: virtual KMS (vkms) available?"
say "kernel $(uname -r)"
( modinfo vkms 2>&1 | head -3; sudo modprobe vkms 2>&1; ls -l /dev/dri/; ls /sys/class/drm/ ) | tee -a "$out"
( zcat /proc/config.gz 2>/dev/null || cat "/boot/config-$(uname -r)" 2>/dev/null ) | grep -E "CONFIG_DRM_VKMS|CONFIG_DRM_VGEM|CONFIG_DRM=|CONFIG_DRM_FAUX|CONFIG_UDMABUF" | tee -a "$out"

say ""; say "== 3. Weston backends available"
ls /usr/lib/x86_64-linux-gnu/libweston-14/ 2>/dev/null | tee -a "$out"
say ""; say "== 4. Mesa drivers present"
ls /usr/lib/x86_64-linux-gnu/dri/ 2>/dev/null | tr '\n' ' ' | tee -a "$out"; say ""
say "done — report in $B/hypr-probe4.txt (+ hyprland-full.log)"

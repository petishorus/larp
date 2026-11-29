#!/usr/bin/env bash
# LARP Full: first boot of a VM installed by install-arch.sh (systemd unit larp-firstboot, as root).
# Mounts the shared folder, runs setup-arch.sh as the user (sudo without a password for the
# duration only), then reboots into Hyprland. Progress in guestinfo.larp.install, log in
# /var/log/larp-firstboot.log. Runs once (/var/lib/larp/firstboot-done).
set -uo pipefail
USERNAME="${LARP_USER:?}"
SUDOERS=/etc/sudoers.d/90-larp-firstboot

step() { echo "==> $*"; vmware-rpctool "info-set guestinfo.larp.install $*" >/dev/null 2>&1 || true; }
cleanup() { rm -f "$SUDOERS"; }
trap cleanup EXIT

step "first boot: shared folder"
mkdir -p /mnt/hgfs
for i in $(seq 1 60); do
    mountpoint -q /mnt/hgfs || vmhgfs-fuse .host:/ /mnt/hgfs -o allow_other 2>/dev/null || true
    [ -f /mnt/hgfs/larp/tools/full-proto/setup-arch.sh ] && break
    sleep 2
done
if [ ! -f /mnt/hgfs/larp/tools/full-proto/setup-arch.sh ]; then
    step "error: shared folder 'larp' not found (VM settings > Options > Shared Folders)"
    exit 1
fi

step "first boot: LARP setup (packages, Hyprland; several minutes)"
echo "$USERNAME ALL=(ALL) NOPASSWD: ALL" > "$SUDOERS"
chmod 440 "$SUDOERS"
if ! runuser -l "$USERNAME" -c 'bash /mnt/hgfs/larp/tools/full-proto/setup-arch.sh'; then
    step "error: setup-arch.sh failed (see /var/log/larp-firstboot.log in the VM)"
    exit 1
fi
cleanup
# setup-arch.sh warns and goes on when a package fails: check that what LARP Full needs is there.
missing=""
for c in Hyprland kitty ghostty waybar rofi wl-paste vmware-rpctool python3; do command -v "$c" >/dev/null || missing="$missing $c"; done
home="$(getent passwd "$USERNAME" | cut -d: -f6)"
for f in larp-full larp-autofit larp-bridge larp-clipboard larp-session larp-run larp-menu larp-windows larp-plugins larp-edges; do [ -x "$home/.local/bin/$f" ] || missing="$missing $f"; done
[ -f "$home/.local/lib/drmclose-shim.so" ] || missing="$missing drmclose-shim"
if [ -n "$missing" ]; then
    step "error: missing after setup:$missing (see /var/log/larp-firstboot.log in the VM)"
    exit 1
fi

mkdir -p /var/lib/larp
touch /var/lib/larp/firstboot-done
step "done"
sleep 2
systemctl reboot

#!/usr/bin/env bash
# LARP Full: unattended Arch Linux install, run by the official Arch ISO (cloud-init) in a VM made by
# install-full.ps1. Do not run it by hand on a machine you care about: it erases the VM's disk.
#
# Input: /root/larp-install.env (LARP_USER, LARP_PASS_B64, LARP_KEYMAP, LARP_TZ), written by the
# cloud-init seed. Progress goes to guestinfo.larp.install (read by install-full.ps1 with vmrun);
# the VM powers off when done. At the first boot, larp-firstboot runs setup-arch.sh as the user
# (from the shared folder), then reboots into Hyprland.
set -euo pipefail
# Started from the shared folder mounted at /run/larp-src (not under /mnt: the new system is
# mounted there and would hide it).
HERE="$(cd "$(dirname "$0")" && pwd)"
case "$HERE" in /mnt/*) echo "run from outside /mnt (see install-full.ps1)" >&2; exit 1 ;; esac
LOG=/root/larp-install.log

step() { echo "==> $*"; vmware-rpctool "info-set guestinfo.larp.install $*" >/dev/null 2>&1 || true; }
fail() { step "error: $*"; echo "[!] $*" >&2; exit 1; }
trap 'fail "line $LINENO: $BASH_COMMAND"' ERR

[ -d /run/archiso ] || fail "not running from the Arch ISO"
[ -f /root/larp-install.env ] || fail "no /root/larp-install.env"
# shellcheck disable=SC1091
. /root/larp-install.env
USERNAME="${LARP_USER:?}"
PASSWORD="$(printf '%s' "${LARP_PASS_B64:?}" | base64 -d)"
KEYMAP="${LARP_KEYMAP:-us}"
TZONE="${LARP_TZ:-UTC}"
[[ "$USERNAME" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || fail "invalid user name: $USERNAME"

step "preparing"
systemctl start pacman-init.service || true      # keyring of the live system
timedatectl set-ntp true || true

# The VM's only disk, empty (made by install-full.ps1). Never a disk with partitions on it.
DISK=""
for d in $(lsblk -dpno NAME,TYPE | awk '$2=="disk"{print $1}'); do
    case "$d" in /dev/sr*|/dev/loop*|/dev/zram*) continue ;; esac
    DISK="$d"; break
done
[ -n "$DISK" ] || fail "no disk found"
if [ "$(lsblk -no NAME "$DISK" | wc -l)" -gt 1 ] && [ "${LARP_FORCE:-0}" != 1 ]; then
    fail "$DISK already has partitions: not erasing it"
fi
case "$DISK" in *nvme*|*mmcblk*) P="${DISK}p" ;; *) P="$DISK" ;; esac

step "partitioning $DISK"
printf 'label: gpt\nsize=1GiB, type=U\ntype=L\n' | sfdisk -q "$DISK"
udevadm settle
mkfs.fat -F 32 -n EFI "${P}1" >/dev/null
mkfs.ext4 -q -F -L larp "${P}2"
mount "${P}2" /mnt
mount --mkdir -o fmask=0077,dmask=0077 "${P}1" /mnt/boot

step "installing the base system (a few minutes)"
pacstrap -K /mnt base linux sudo networkmanager openssh open-vm-tools gtkmm3 zram-generator \
    efibootmgr nano bash-completion >/dev/null
genfstab -U /mnt >> /mnt/etc/fstab

step "configuring the system"
ROOT_PARTUUID="$(blkid -s PARTUUID -o value "${P}2")"
arch-chroot /mnt /bin/bash -e <<CHROOT
ln -sf "/usr/share/zoneinfo/$TZONE" /etc/localtime || ln -sf /usr/share/zoneinfo/UTC /etc/localtime
hwclock --systohc || true
sed -i 's/^#en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
locale-gen >/dev/null
echo LANG=en_US.UTF-8 > /etc/locale.conf
echo "KEYMAP=$KEYMAP" > /etc/vconsole.conf
echo larpfull > /etc/hostname
printf '127.0.0.1 localhost\n::1 localhost\n127.0.1.1 larpfull\n' > /etc/hosts
printf '[zram0]\nzram-size = ram / 2\n' > /etc/systemd/zram-generator.conf

useradd -m -G wheel,video,render,input -s /bin/bash "$USERNAME"
passwd -l root >/dev/null
echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/10-wheel
chmod 440 /etc/sudoers.d/10-wheel

bootctl install --esp-path=/boot >/dev/null 2>&1 || bootctl install --esp-path=/boot --no-variables >/dev/null
printf 'default arch.conf\ntimeout 0\neditor no\n' > /boot/loader/loader.conf
printf 'title Arch Linux (LARP Full)\nlinux /vmlinuz-linux\ninitrd /initramfs-linux.img\noptions root=PARTUUID=$ROOT_PARTUUID rw zswap.enabled=0 quiet\n' \
    > /boot/loader/entries/arch.conf

systemctl enable NetworkManager sshd vmtoolsd vmware-vmblock-fuse systemd-timesyncd >/dev/null 2>&1
CHROOT
printf '%s:%s\n' "$USERNAME" "$PASSWORD" | arch-chroot /mnt chpasswd
if [ -n "${LARP_SSH_KEY:-}" ]; then   # Claude Desktop on Windows reaches the rices over SSH (rice connect)
    install -d -m 700 "/mnt/home/$USERNAME/.ssh"
    printf '%s\n' "$LARP_SSH_KEY" > "/mnt/home/$USERNAME/.ssh/authorized_keys"
    chmod 600 "/mnt/home/$USERNAME/.ssh/authorized_keys"
    arch-chroot /mnt chown -R "$USERNAME:$USERNAME" "/home/$USERNAME/.ssh"
fi

# First boot: the LARP setup (packages, Hyprland, helpers) as the user, then a reboot into Hyprland.
install -m 755 "$HERE/firstboot.sh" /mnt/usr/local/bin/larp-firstboot
cat > /mnt/etc/systemd/system/larp-firstboot.service <<UNIT
[Unit]
Description=LARP Full: first boot setup
After=network-online.target vmtoolsd.service
Wants=network-online.target vmtoolsd.service
ConditionPathExists=!/var/lib/larp/firstboot-done

[Service]
Type=oneshot
Environment=LARP_USER=$USERNAME
ExecStart=/usr/local/bin/larp-firstboot
StandardOutput=append:/var/log/larp-firstboot.log
StandardError=append:/var/log/larp-firstboot.log
TimeoutStartSec=infinity

[Install]
WantedBy=multi-user.target
UNIT
arch-chroot /mnt systemctl enable larp-firstboot.service NetworkManager-wait-online.service >/dev/null 2>&1
cp "$LOG" /mnt/var/log/larp-install.log 2>/dev/null || true

# pacstrap -K leaves GnuPG daemons running on the new system's keyring: /mnt stays busy.
sync
pkill -f 'gpg-agent|keyboxd|dirmngr' 2>/dev/null || true
sleep 1
umount -R /mnt 2>/dev/null || { sleep 3; umount -R /mnt 2>/dev/null; } || umount -Rl /mnt || true
step "installed"
systemctl poweroff

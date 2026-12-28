#!/usr/bin/env bash
# Nakaniwa on WSL (decisions 0014, 0015): first steps of a fresh Arch WSL instance,
# as root. naka install (box/windows/naka.ps1) runs it; by hand:
#   wsl -d LARP-Full-WSL -u root -- bash /mnt/c/.../distros/arch/bootstrap-root.sh <user> [YYYY/MM/DD]
# - pacman keyring (the image's first-run script is skipped by --no-launch)
# - packages pinned to one day of the Arch Linux Archive (distros/arch/pins.env), so Hyprland,
#   aquamarine and the patch applied to it stay in step; a later date is a deliberate change
#   (re-test, docs/MAINTENANCE.md)
# - sudo without a password for <user> (like the VM's dev-vm.sh), <user> the default WSL user
set -euo pipefail
user="${1:?usage: bootstrap-root.sh <user> [archive date YYYY/MM/DD]}"
# shellcheck source=distros/arch/pins.env
. "$(dirname "$0")/pins.env"
date="${2:-$NAKA_ARCHIVE_DATE}"
[[ "$date" =~ ^[0-9]{4}/[0-9]{2}/[0-9]{2}$ ]] || { echo "bootstrap-root.sh: archive date must be YYYY/MM/DD, not '$date'" >&2; exit 1; }
[ "$(id -u)" -eq 0 ] || { echo "bootstrap-root.sh: run as root" >&2; exit 1; }
[ -f /etc/arch-release ] || { echo "bootstrap-root.sh: not Arch Linux" >&2; exit 1; }
say() { printf '\n==> %s\n' "$*"; }

say "pacman keyring"
if [ ! -s /etc/pacman.d/gnupg/pubring.gpg ] && [ ! -s /etc/pacman.d/gnupg/pubring.kbx ]; then
  pacman-key --init >/dev/null 2>&1
  pacman-key --populate archlinux >/dev/null 2>&1
fi

say "packages pinned to the Arch Linux Archive of $date"
printf '# Nakaniwa: pinned (distros/arch/bootstrap-root.sh)\nServer = https://archive.archlinux.org/repos/%s/$repo/os/$arch\n' \
  "$date" > /etc/pacman.d/mirrorlist
echo "$date" > /etc/naka-archive-date
# The archive may hold a package older than the image's: allow going back once.
pacman -Syyuu --noconfirm
pacman -S --needed --noconfirm sudo

say "user $user"
id -u "$user" >/dev/null 2>&1 || useradd -m -s /bin/bash -G wheel,video,render "$user"
usermod -aG wheel,video,render "$user"
echo "$user ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/90-nakaniwa
chmod 440 /etc/sudoers.d/90-nakaniwa
if grep -q '^\[user\]' /etc/wsl.conf; then
  sed -i "/^\[user\]/,/^\[/ s/^default=.*/default=$user/" /etc/wsl.conf
else
  printf '\n[user]\ndefault=%s\n' "$user" >> /etc/wsl.conf
fi
# The instance is not a login on a console: keep the locale simple and present.
grep -q '^en_US.UTF-8' /etc/locale.gen || { echo 'en_US.UTF-8 UTF-8' >> /etc/locale.gen; locale-gen >/dev/null; }
[ -f /etc/locale.conf ] || echo 'LANG=en_US.UTF-8' > /etc/locale.conf
echo "bootstrap done: user $user, archive $date"

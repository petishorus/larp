#!/usr/bin/env bash
# LARP Full: turn the VM into a development VM, once (in the VM, or from Windows with
#   ssh -t -F "$env:LOCALAPPDATA\LARP\ssh_config" larp-full bash /mnt/hgfs/larp/tools/full-proto/dev-vm.sh
# ). It asks your password one last time, then:
#  - sudo without a password for your user (an AI assistant can run setup-arch.sh, pacman…:
#    it cannot type a password). Only for a VM you develop on; undo: dev-vm.sh --undo
#  - git, jq, grim and the build tools are installed
#  - the repository's shared folder is checked
set -u
file=/etc/sudoers.d/90-larp-dev
if [ "${1:-}" = "--undo" ]; then
  sudo rm -f "$file" && echo "sudo asks for the password again"
  exit
fi
echo "== sudo without a password for $USER (development VM)"
tmp=$(mktemp)
echo "$USER ALL=(ALL) NOPASSWD: ALL   # LARP development VM: tools/full-proto/dev-vm.sh --undo" > "$tmp"
if sudo visudo -cf "$tmp" >/dev/null; then
  sudo install -m 440 -o root -g root "$tmp" "$file" && echo "  ok: $file"
else
  echo "  could not check the rule; nothing changed"
fi
rm -f "$tmp"
echo "== tools"
sudo pacman -S --needed --noconfirm git jq grim slurp make gcc pkgconf >/dev/null && echo "  ok: git jq grim slurp make gcc pkgconf"
echo "== shared folder"
if [ -f /mnt/hgfs/larp/tools/full-proto/vm.sh ]; then echo "  ok: /mnt/hgfs/larp"
else echo "  /mnt/hgfs/larp missing: VMware → VM → Settings → Options → Shared Folders → add the repository as 'larp'"; fi
echo "== done. From Windows:  bash tools/vm doctor"

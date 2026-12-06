#!/bin/bash
# prime-run: start a program on the discrete GPU, as nvidia-prime's prime-run on a native laptop.
# The desktop (Hyprland, the terminal) stays on Windows' default GPU, the integrated one, which
# reacts fastest from idle; a 3D program or a game draws on the discrete one and hands Hyprland its
# images in shared memory as every program does here, so there is no cross-GPU cost
# (docs/wsl-gpu/native-audit.md, 2026-12-06: glmark2 69 -> 105 images/s, the desktop as reactive).
#
#   prime-run COMMAND [ARGS...]   run COMMAND on the discrete GPU (or as is when there is none)
#   prime-run --check             exit 0 when there is a discrete GPU (the menus offer it then)
#   prime-run --name              print the part of its name Mesa d3d12 looks for (e.g. NVIDIA)
#
# Which GPU: LARP_DGPU, else ~/.config/wsl-desktop/full/dgpu (a part of the adapter's name, e.g.
# NVIDIA or AMD), else NVIDIA when WSL has an NVIDIA GPU (nvidia-smi -L, checked once per boot).
# Mesa d3d12 reads MESA_D3D12_DEFAULT_ADAPTER_NAME; a name that matches no GPU (the discrete one
# switched off, e.g. G-Helper's Eco mode) falls back to the default GPU, so nothing breaks.
dgpu() {
    [ -n "${LARP_DGPU:-}" ] && { echo "$LARP_DGPU"; return; }
    local f="$HOME/.config/wsl-desktop/full/dgpu"
    [ -s "$f" ] && { head -1 "$f"; return; }
    local cache="${XDG_RUNTIME_DIR:-/tmp}/larp-dgpu"
    if [ ! -e "$cache" ]; then
        local smi=/usr/lib/wsl/lib/nvidia-smi
        if [ -x "$smi" ] && timeout 5 "$smi" -L 2>/dev/null | grep -q '^GPU '; then echo NVIDIA; else echo; fi > "$cache"
    fi
    cat "$cache"
}

case "${1:-}" in
    --check) [ -n "$(dgpu)" ]; exit ;;
    --name) dgpu; exit ;;
    ""|-h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
esac
name="$(dgpu)"
[ -n "$name" ] && export MESA_D3D12_DEFAULT_ADAPTER_NAME="$name"
exec "$@"

#!/usr/bin/env bash
# =============================================================================
#  Ricing extension — remove (inside the LARP instance, as the normal user)
#  Takes the `rice` command away and puts the Box's default look back if a rice was in place.
#  Your own rices (~/.config/wsl-desktop/rices) are kept: installing Ricing again finds them.
# =============================================================================
set -u
BIN="$HOME/.local/bin"
cur=$(cat "$HOME/.config/wsl-desktop/current" 2>/dev/null || echo base)
rm -f "$BIN/rice" "$HOME/.local/share/applications/larp-make-rice.desktop"
if [ "$cur" != base ]; then
  echo "Ricing: the rice '$cur' was in place: back to the default look"
  "$BIN/larp-look" base >/dev/null || echo "Ricing: larp-look base failed (see ~/.cache/wsl-desktop/look.log)"
fi
echo "Ricing: removed (your rices stay in ~/.config/wsl-desktop/rices)"

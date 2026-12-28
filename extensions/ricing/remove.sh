#!/usr/bin/env bash
# =============================================================================
#  Ricing extension — remove (inside the Nakaniwa instance, as the normal user)
#  Takes the `rice` command away and puts the Box's default look back if a rice was in place.
#  Your own rices (~/.config/nakaniwa/rices) are kept: installing Ricing again finds them.
# =============================================================================
set -u
BIN="$HOME/.local/bin"
cur=$(cat "$HOME/.config/nakaniwa/current" 2>/dev/null || echo base)
rm -f "$BIN/rice" "$HOME/.local/share/applications/naka-make-rice.desktop" \
      "$HOME/.local/share/icons/hicolor/scalable/apps/naka-make-rice.svg" "$HOME/.config/nakaniwa/full/.make-a-rice-pinned"
pins="$HOME/.config/nakaniwa/full/dock-pins"   # the app leaves the dock with it
[ -f "$pins" ] && { grep -vx naka-make-rice "$pins" > "$pins.new"; mv "$pins.new" "$pins"; }
pkill -f "qs -n -p .*extensions/ricing/app" 2>/dev/null
if [ "$cur" != base ]; then
  echo "Ricing: the rice '$cur' was in place: back to the default look"
  "$BIN/naka-look" base >/dev/null || echo "Ricing: naka-look base failed (see ~/.cache/nakaniwa/look.log)"
fi
echo "Ricing: removed (your rices stay in ~/.config/nakaniwa/rices)"

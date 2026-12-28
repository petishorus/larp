#!/usr/bin/env bash
# Nakaniwa was called LARP until 2.6.0 (decision 0024). setup-wsl.sh runs this first, as the normal user:
#   1. an instance made by LARP is converted once: its folders, settings and markers get the new names;
#   2. every instance keeps the old names as links, for the rices shared before 3.0.0 and for lines
#      you wrote yourself: larp-menu runs naka-menu, ~/.config/wsl-desktop is ~/.config/nakaniwa.
# The only place in the instance that knows the old names. Safe to run again.
#   bash box/linux/from-larp.sh            1, then 2
#   bash box/linux/from-larp.sh --links    2 only (setup-wsl.sh, once the new commands are there)
set -u
BIN="$HOME/.local/bin"
FOLDERS=(.local/share/wsl-desktop .local/share/wsl-desktop-rices .config/wsl-desktop .cache/wsl-desktop)
new_name() { printf '%s' "${1/wsl-desktop/nakaniwa}"; }
root() { [ -z "${NAKA_TEST:-}" ] || return 0; sudo -n "$@"; }   # NAKA_TEST: tools/check.sh, in a folder of its own

convert() {
  echo "LARP is now called Nakaniwa: converting this instance"
  # What runs under the old names would keep them until a restart (naka update stopped the window)
  [ -n "${NAKA_TEST:-}" ] || { pkill -x larp-stream; pkill -x start-hyprland; pkill -x Hyprland; pkill -f '[.]local/bin/larp-'; }

  local f n
  for f in "${FOLDERS[@]}"; do
    n=$(new_name "$f")
    [ -d "$HOME/$f" ] && [ ! -L "$HOME/$f" ] || continue
    if [ -e "$HOME/$n" ]; then
      # both there (a conversion that was stopped): what is missing in the new one goes there
      cp -an "$HOME/$f/." "$HOME/$n/" && rm -rf "${HOME:?}/$f"
    else
      mv "$HOME/$f" "$HOME/$n"
    fi || { echo "could not move ~/$f to ~/$n"; return 1; }
  done

  # The title bars' plugin, built for this Hyprland (naka-plugins builds it again if it must)
  if [ -d "$HOME/.local/lib/larp" ] && [ ! -e "$HOME/.local/lib/nakaniwa" ]; then mv "$HOME/.local/lib/larp" "$HOME/.local/lib/nakaniwa"; fi

  # Settings that hold a path or a name of LARP
  local full="$HOME/.config/nakaniwa/full"
  [ -e "$HOME/Pictures/larp.jpg" ] && mv "$HOME/Pictures/larp.jpg" "$HOME/Pictures/nakaniwa.jpg"
  for f in "$full"/*.conf "$full"/*.env "$full"/*.lua "$full"/*.ini "$full"/session.list "$full"/dock-pins \
           "$HOME/.config/nakaniwa/shell.sh" "$HOME/.bashrc" "$HOME/.bash_profile"; do
    [ -f "$f" ] || continue
    sed -i --follow-symlinks -e 's/wsl-desktop/nakaniwa/g' -e 's/\blarp-\(jade-tide\|jade\|tide\)\.jpg/naka-\1.jpg/g' \
           -e 's|Pictures/larp\.jpg|Pictures/nakaniwa.jpg|g' -e 's|\.local/bin/larp-|.local/bin/naka-|g' \
           -e 's/\blarp-\(settings\|make-rice\)\b/naka-\1/g' -e 's/_G\.larp_/_G.naka_/g' \
           -e 's/\bLARP_/NAKA_/g' -e 's/\bLARP-1\b/NAKA-1/g' "$f"
  done

  # Files LARP wrote in your folders, known by a line of its own: that line in the new words, so that
  # they are still updated (a file without it is yours, and stays as it is)
  for f in "$HOME"/.local/share/applications/*.desktop; do
    [ -f "$f" ] || continue
    sed -i -e 's/^X-LARP-/X-Nakaniwa-/' -e 's/^# started through larp-terminal by LARP$/# started through naka-terminal by Nakaniwa/' \
           -e 's|/\.local/bin/larp-terminal|/.local/bin/naka-terminal|g' "$f"
  done
  for f in "$HOME"/.config/*/User/settings.json; do
    [ -f "$f" ] && sed -i 's|"// LARP":|"// Nakaniwa":|' "$f"
  done
  for f in "$HOME"/.mozilla/firefox/*/user.js "$HOME"/.config/mozilla/firefox/*/user.js \
           "$HOME"/.mozilla/firefox/*/chrome/*.css "$HOME"/.config/mozilla/firefox/*/chrome/*.css; do
    [ -f "$f" ] && sed -i 's/LARP rice/Nakaniwa rice/g' "$f"
  done
  [ -f "$HOME/.config/Thunar/uca.xml" ] && sed -i 's|<unique-id>larp-terminal<|<unique-id>naka-terminal<|' "$HOME/.config/Thunar/uca.xml"

  # Written again under the new names by setup-wsl.sh and the extensions
  rm -f "$HOME"/.local/share/applications/larp-*.desktop "$HOME"/.local/share/icons/hicolor/scalable/apps/larp-*.svg \
        "$HOME/.config/ghostty/larp-rice" "$HOME/.config/foot/larp-rice.ini" "$HOME/.config/kitty/larp-rice.conf"
  for n in autofit bridge clipboard control edges ext look menu notify plugins run session settings start-menu terminal windows; do
    rm -f "$BIN/larp-$n"
  done
  rm -rf "$HOME/.cache/larp-stream" "$HOME/.cache/larp-aquamarine"

  # The system's side. The new sudoers file is checked before the old one goes: without either, no sudo.
  if [ -z "${NAKA_TEST:-}" ] && [ -f /etc/larp-archive-date ]; then root mv /etc/larp-archive-date /etc/naka-archive-date; fi
  if [ -z "${NAKA_TEST:-}" ] && root test -f /etc/sudoers.d/90-larp; then
    root cp -p /etc/sudoers.d/90-larp /etc/sudoers.d/90-nakaniwa && root visudo -cqf /etc/sudoers.d/90-nakaniwa \
      && root rm -f /etc/sudoers.d/90-larp
  fi
  root rm -f /etc/pacman.d/hooks/zz-larp-start-menu.hook
  root rm -rf /usr/local/lib/larp
  root sh -c 'grep -lsF X-LARP- /usr/share/applications/*.desktop | while read -r f; do
    sed -i --follow-symlinks "s/^X-LARP-/X-Nakaniwa-/" "$f"; done'
  return 0
}

links() {
  local f n w="$HOME/.local/share/nakaniwa"
  mkdir -p "$HOME/.cache/nakaniwa"          # older rices write in ~/.cache/wsl-desktop
  for f in "${FOLDERS[@]}"; do
    n=$(new_name "$f")
    if [ -d "$HOME/$n" ] && { [ ! -e "$HOME/$f" ] || [ -L "$HOME/$f" ]; }; then ln -sfn "$HOME/$n" "$HOME/$f"; fi
  done
  for f in "$BIN"/naka-*; do
    [ -f "$f" ] || continue
    n="$BIN/larp-${f##*/naka-}"
    if [ ! -e "$n" ] || [ -L "$n" ]; then ln -sfn "${f##*/}" "$n"; fi
  done
  # The pictures of the shared folder that older rices show: the logo of the bar, the backgrounds
  for f in "$w"/box/desktop/icons/naka-*.svg "$w"/assets/wallpapers/naka-*.jpg; do
    [ -f "$f" ] && ln -sfn "${f##*/}" "${f%/*}/larp-${f##*/naka-}"
  done
  [ -f "$w/box/desktop/icons/nakaniwa.png" ] && ln -sfn nakaniwa.png "$w/box/desktop/icons/larp.png"
  return 0
}

if [ "${1:-}" != --links ]; then
  old=0
  for f in "${FOLDERS[@]}"; do [ -d "$HOME/$f" ] && [ ! -L "$HOME/$f" ] && old=1; done
  if [ "$old" = 1 ] || { [ -z "${NAKA_TEST:-}" ] && [ -f /etc/larp-archive-date ]; }; then convert || exit 1; fi
fi
links

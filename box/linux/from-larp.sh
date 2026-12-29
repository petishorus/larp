#!/usr/bin/env bash
# Nakaniwa was called LARP until 2.6.0 (decision 0024). setup-wsl.sh runs this first, as the normal user:
#   1. an instance made by LARP is converted once: its folders and markers get the new names;
#   2. every instance keeps the old names as links, for the rices shared before 3.0.0 and for lines
#      you wrote yourself: larp-menu runs naka-menu, ~/.config/wsl-desktop is ~/.config/nakaniwa.
#      The settings get the new names here, and LARP's own programs go, once Nakaniwa's are there: a
#      failed update leaves a LARP that opens as it was.
# Safe to run again. The other lines that know the old names keep older rices working (look.sh, menu.sh,
# hyprland.lua, settings.sh, make.sh) or open a LARP put back by naka restore (session.sh).
#   bash box/linux/from-larp.sh            1, then 2
#   bash box/linux/from-larp.sh --links    2 only (setup-wsl.sh, once the new commands are there)
set -u
BIN="$HOME/.local/bin"
FOLDERS=(.local/share/wsl-desktop .local/share/wsl-desktop-rices .config/wsl-desktop .cache/wsl-desktop)
FULL="$HOME/.config/nakaniwa/full"
CMDS='autofit\|bridge\|clipboard\|control\|edges\|ext\|look\|menu\|notify\|plugins\|run\|session\|settings\|start-menu\|terminal\|windows'
new_name() { printf '%s' "${1/wsl-desktop/nakaniwa}"; }
# A folder of LARP, or a link to it (dotfiles); not the link that links() makes to the new folder
is_old() { [ -d "$HOME/$1" ] && [ "$(readlink -f "$HOME/$1")" != "$(readlink -f "$HOME/$(new_name "$1")")" ]; }
root() { [ -z "${NAKA_TEST:-}" ] || return 0; sudo "$@"; }   # NAKA_TEST: tools/check.sh, in a folder of its own

settings() {   # files that hold a path or a name of LARP: the new ones
  local f
  for f; do
    [ -f "$f" ] && grep -qi 'larp\|wsl-desktop' "$f" || continue
    sed -i --follow-symlinks -e 's#\(\.config\|\.cache\|\.local/share\)/wsl-desktop\b#\1/nakaniwa#g' \
           -e 's#\(\.local/share/nakaniwa/assets/wallpapers\)/larp-\(jade-tide\|jade\|tide\)\.jpg#\1/naka-\2.jpg#g' \
           -e 's|Pictures/larp\.jpg|Pictures/nakaniwa.jpg|g' -e 's#\.local/bin/larp-\('"$CMDS"'\)\([^A-Za-z0-9_-]\|$\)#.local/bin/naka-\1\2#g' \
           -e '/NAKA_/!s/\bLARP_\(NO_GREETING\|NO_GLOW\|FASTFETCH\|DGPU\)=\("[^"]*"\|[^ ;"]*\)/NAKA_\1=\2 LARP_\1=\2/' \
           -e 's/\blarp-\(settings\|make-rice\)\b/naka-\1/g' -e 's/_G\.larp_/_G.naka_/g' \
           -e 's/\bLARP-1\b/NAKA-1/g' "$f"
  done
}

convert() {
  echo "LARP is now called Nakaniwa: converting this instance"
  # What runs under the old names would keep them until a restart (naka update stopped the window)
  [ -n "${NAKA_TEST:-}" ] || { pkill -x larp-stream; pkill -x start-hyprland; pkill -x Hyprland; pkill -f '[.]local/bin/larp-'; }

  local f n
  for f in "${FOLDERS[@]}"; do
    n=$(new_name "$f")
    is_old "$f" || continue
    if [ -e "$HOME/$n" ]; then
      # both there (a conversion that was stopped): what is missing in the new one goes there
      cp -an "$HOME/$f/." "$HOME/$n/" && rm -rf "${HOME:?}/$f"
    else
      mv "$HOME/$f" "$HOME/$n"
    fi || { echo "could not move ~/$f to ~/$n"; return 1; }
  done

  # The title bars' plugin, built for this Hyprland (naka-plugins builds it again if it must): a copy, LARP's
  # goes with its programs
  if [ -d "$HOME/.local/lib/larp" ] && [ ! -e "$HOME/.local/lib/nakaniwa" ]; then cp -a "$HOME/.local/lib/larp" "$HOME/.local/lib/nakaniwa"; fi
  [ -f "$HOME/.local/lib/nakaniwa/hyprbars.version" ] && sed -i 's/+larp/+nakaniwa/' "$HOME/.local/lib/nakaniwa/hyprbars.version"

  # What LARP built stays good (its patch of aquamarine: the same code, other comments), and its window
  # still finds larp-stream until the new one is built
  [ -f /opt/aqp/version ] && root sed -i 's/ 1fd580611a8bd3f2$/ 99705dfb34c90210/' /opt/aqp/version
  if [ -d "$HOME/.cache/larp-stream" ] && [ ! -L "$HOME/.cache/larp-stream" ] && [ ! -e "$HOME/.cache/naka-stream" ]; then
    mv "$HOME/.cache/larp-stream" "$HOME/.cache/naka-stream"
  fi

  # Where setup-wsl.sh looks for a line of its own: that line in the new words (a file without it is
  # yours, and stays as it is)
  settings "$HOME/.bashrc" "$HOME/.bash_profile"
  for f in "$HOME"/.local/share/applications/*.desktop; do
    grep -qs '^X-LARP-\|^# started through larp-terminal by LARP$' "$f" || continue
    sed -i --follow-symlinks -e 's/^X-LARP-/X-Nakaniwa-/' -e 's/^# started through larp-terminal by LARP$/# started through naka-terminal by Nakaniwa/' "$f"
  done
  grep -qs '<unique-id>larp-terminal<' "$HOME/.config/Thunar/uca.xml" && sed -i --follow-symlinks 's|<unique-id>larp-terminal<|<unique-id>naka-terminal<|' "$HOME/.config/Thunar/uca.xml"

  rm -rf "$HOME/.cache/larp-aquamarine"

  # The system's side. The new sudoers file is checked before the old one goes: without either, no sudo.
  if [ -z "${NAKA_TEST:-}" ] && root test -f /etc/sudoers.d/90-larp; then
    root cp -p /etc/sudoers.d/90-larp /etc/sudoers.d/90-nakaniwa && root visudo -cqf /etc/sudoers.d/90-nakaniwa \
      && root rm -f /etc/sudoers.d/90-larp
  fi
  root rm -f /etc/pacman.d/hooks/zz-larp-start-menu.hook
  root rm -rf /usr/local/lib/larp
  root sh -c 'grep -lsF X-LARP- /usr/share/applications/*.desktop | while read -r f; do
    sed -i --follow-symlinks "s/^X-LARP-/X-Nakaniwa-/" "$f"; done'
  # Last: while it is there, the next run converts again (a conversion that was stopped)
  if [ -z "${NAKA_TEST:-}" ] && [ -f /etc/larp-archive-date ]; then root mv /etc/larp-archive-date /etc/naka-archive-date; fi
  return 0
}

links() {
  local f n c w="$HOME/.local/share/nakaniwa" a="$HOME/.local/share/applications"
  mkdir -p "$HOME/.cache/nakaniwa"          # older rices write in ~/.cache/wsl-desktop
  for f in "${FOLDERS[@]}"; do
    n=$(new_name "$f")
    if [ -d "$HOME/$n" ] && { [ ! -e "$HOME/$f" ] || [ -L "$HOME/$f" ]; }; then ln -sfn "$HOME/$n" "$HOME/$f"; fi
  done
  # LARP's own files go, and its settings change, once the new ones are there: a failed update leaves a
  # LARP that opens as it was
  if [ -e "$HOME/.cache/naka-stream/larp-stream" ]; then      # LARP's window, as long as it is there, finds its program
    ln -sfn naka-stream "$HOME/.cache/larp-stream"
    [ -e "$HOME/.cache/naka-stream/naka-stream" ] && ln -sfn naka-stream "$HOME/.cache/naka-stream/larp-stream"
  fi
  if [ -e "$a/naka-settings.desktop" ]; then
    settings "$FULL"/*.conf "$FULL"/*.env "$FULL"/*.lua "$FULL"/*.ini "$FULL"/session.list "$FULL"/dock-pins
    for f in "$a"/*.desktop; do
      grep -qs '/\.local/bin/larp-terminal\b' "$f" && sed -i --follow-symlinks 's|/\.local/bin/larp-terminal\b|/.local/bin/naka-terminal|g' "$f"
    done
    for f in "$HOME"/.mozilla/firefox/*/user.js "$HOME"/.config/mozilla/firefox/*/user.js \
             "$HOME"/.mozilla/firefox/*/chrome/*.css "$HOME"/.config/mozilla/firefox/*/chrome/*.css; do
      grep -qs 'LARP rice' "$f" && sed -i --follow-symlinks 's/LARP rice/Nakaniwa rice/g' "$f"
    done
    if [ -e "$HOME/Pictures/nakaniwa.jpg" ]; then rm -f "$HOME/Pictures/larp.jpg"      # the background's copy, made again
    elif [ -e "$HOME/Pictures/larp.jpg" ]; then mv "$HOME/Pictures/larp.jpg" "$HOME/Pictures/nakaniwa.jpg"; fi
    rm -rf "$HOME/.local/lib/larp"
    rm -f "$a"/larp-{settings,make-rice}.desktop "$HOME"/.local/share/icons/hicolor/scalable/apps/larp-{settings,make-rice}.svg \
          "$HOME/.config/ghostty/larp-rice" "$HOME/.config/foot/larp-rice.ini" "$HOME/.config/kitty/larp-rice.conf"
  fi
  for f in "$BIN"/naka-*; do
    [ -f "$f" ] && [ ! -L "$f" ] || continue      # a link: the program of an older rice (look.sh)
    c=${f##*/naka-}; n="$BIN/larp-$c"
    if [ -f "$n" ] && [ ! -L "$n" ] && grep -qx "$CMDS" <<< "$c"; then rm -f "$n"; fi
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
  for f in "${FOLDERS[@]}"; do is_old "$f" && old=1; done
  if [ "$old" = 1 ] || { [ -z "${NAKA_TEST:-}" ] && [ -f /etc/larp-archive-date ]; }; then convert || exit 1; fi
fi
links

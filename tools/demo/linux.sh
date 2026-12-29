#!/usr/bin/env bash
# The Linux side of the demo (see film.ps1, which runs it in a throwaway instance):
#   linux.sh prepare            once: the small pointer/keyboard program, the autumn wallpaper, a copy of the base rice
#   linux.sh quit <en|fr>       before the window opens: the base look, that language, nothing running
#   linux.sh idea|live|steps|full|result <en|fr>   the scenes, and what is set up before two of them
# It empties ~/Pictures and ~/.config/nakaniwa/rices, and changes the language: never run it in your own instance.
set -u
here="$(cd "$(dirname "$0")" && pwd)"; repo="$(cd "$here/../.." && pwd)"
l=${2:-en}; name=autumn-evening; [ "$l" = fr ] && name=soir-dautomne
W=~/.local/share/nakaniwa; C=~/.config/nakaniwa; R=$C/rices/$name; T=~/demo; ui=$T/ui
export XDG_RUNTIME_DIR=/run/user/$(id -u) PATH="$HOME/.local/bin:$PATH" NAKA_OUTSIDE=1
HYPRLAND_INSTANCE_SIGNATURE=$(hyprctl instances -j | jq -r '.[0].instance // empty') WAYLAND_DISPLAY=$(hyprctl instances -j | jq -r '.[0].wl_socket // empty')
export HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY
x() { hyprctl dispatch "hl.dsp.exec_cmd([[$1]])" >/dev/null; }
said() { echo "$1 $(date +%s%3N)"; }          # compose.py cuts the scenes at these times
place() {  # address width height x y
  hyprctl dispatch "hl.dsp.window.resize({ x=$2, y=$3, window=\"address:$1\" })" >/dev/null
  hyprctl dispatch "hl.dsp.window.move({ x=$4, y=$5, window=\"address:$1\" })" >/dev/null
}
quiet() { pkill -f extensions/ricing/app; pkill -f "rice dev"; pkill -x inotifywait; pkill -x ghostty; thunar -q; pkill -ix thunar; sleep .5; }
autumn() {  # the copy of the base rice under its name, on the desktop; no "Config reloaded" pop-up
  rm -rf "$R"; mkdir -p "${R%/*}"; cp -r $T/rice0 "$R"; grep -rl autumn-evening "$R" | xargs -r sed -i "s/autumn-evening/$name/g"
  [ "${1:-}" != done ] || python3 "$here/autumn.py" all "$R" $T/autumn.jpg
  rice apply "$name" >/tmp/apply.log 2>&1; tail -1 /tmp/apply.log; sleep 4
  pkill -x qs; sleep 1; x "env QS_NO_RELOAD_POPUP=1 qs"; sleep 2
}
terminal() { x ghostty; sleep 2.5; A=$(hyprctl clients -j | jq -r '.[0].address'); place "$A" 620 380 80 52; }
# A WSL instance takes the PC's name: another one for the terminal's greeting
echo nakaniwa | sudo tee /proc/sys/kernel/hostname >/dev/null

case "${1:-}" in
  prepare)
    sudo pacman -S --needed --noconfirm python-pillow python-numpy python-scipy jq 2>&1 | tail -1
    mkdir -p $T; B=~/.cache/naka-stream
    gcc -O1 -w -I$B -o $ui "$here/ui.c" $B/virtual-keyboard-unstable-v1-protocol.c $B/wlr-virtual-pointer-unstable-v1-protocol.c -lwayland-client -lxkbcommon -lm || exit 1
    python3 "$here/autumn.py" wallpaper "$repo" $T/autumn.jpg
    rm -rf $T/rice0 $C/rices/autumn-evening; rice new autumn-evening --like base 2>&1 | tail -1; mv $C/rices/autumn-evening $T/rice0 ;;
  quit)
    [ "$(cat $C/current 2>/dev/null || echo base)" = base ] || rice reset 2>&1 | tail -1
    sleep 2; quiet; pkill -x start-hyprland; pkill -x Hyprland; pkill -x naka-stream; sleep 1; rm -rf "${C:?}/rices/"*
    lang=en_US.UTF-8; [ "$l" = fr ] && lang=fr_FR.UTF-8
    echo "LANG=$lang" | sudo tee /etc/locale.conf ~/.config/locale.conf >/dev/null
    sed -i "s/^language=.*/language=$lang/" $C/full/settings.env; sed -i "s/\(\"LANG\", \)\"[^\"]*\"/\1\"$lang\"/" $C/full/settings.lua
    printf 'lang=%s\nai=desktop\n' "$l" > $C/make-a-rice.env ;;
  idea)
    if [ "$l" = fr ]; then export KL=fr; n="Soir d'automne"; i="une soirée d'automne douillette, des oranges chauds, des coins bien ronds"
    else n="Autumn evening"; i="a cosy autumn evening, warm oranges, very round windows"; fi
    pkill -f extensions/ricing/app; sleep 1.2; $ui m 900 600 1776 1068 w 1200
    said start; $ui g 900 600 52 388 w 150 c; said click
    until hyprctl clients -j | grep -q naka-make-rice; do sleep .1; done; sleep 1; said shown
    GAP=26 $ui g 52 388 1000 385 c w 150 t "$n"; said name
    $ui w 250 g 1000 385 1100 560 w 80 s 9 w 550; said scrolled
    GAP=30 $ui g 1100 560 1060 212 c w 150 t "$i"; said idea
    $ui w 500 g 1060 212 880 420 w 700 g 880 420 1500 840 w 700; said end ;;
  live)
    quiet; autumn; x "bash -lc 'NAKA_OUTSIDE=1 rice dev $name >/tmp/dev.log 2>&1'"; sleep 4; terminal
    $ui m 1500 560 1776 1068; sleep 1; tail -2 /tmp/dev.log ;;
  steps) sleep 1; said start; python3 "$here/autumn.py" steps "$R" $T/autumn.jpg 1.35; sleep 1; said end ;;
  full)
    quiet; autumn done
    rm -rf ~/Pictures/*.jpg; cp $T/autumn.jpg ~/Pictures/autumn-evening.jpg; cp $W/assets/wallpapers/naka-*.jpg ~/Pictures/
    terminal; x "thunar $HOME/Pictures"; sleep 3; B=$(hyprctl clients -j | jq -r --arg a "$A" '.[]|select(.address!=$a).address'); place "$B" 466 282 690 406
    $ui m 1500 200 1776 1068; sleep 1 ;;
  result)
    sleep 1; said start; $ui w 1500 g 1500 200 1700 20 w 80 c; said panel; $ui w 2100 c w 250 g 1700 20 34 1020 w 80 c; said grid
    $ui w 2300 c w 250 g 34 1020 420 520 w 100 c w 100 g 420 520 1560 230; said rest; $ui w 3200; said end ;;
  *) echo "linux.sh prepare|quit|idea|live|steps|full|result [en|fr]" >&2; exit 2 ;;
esac

#!/usr/bin/env bash
# =============================================================================
#  LARP — larp-menu: the LARP menu (Super+Escape, or the LARP button of the bar)
#    larp-menu            a start menu: apps, windows, change the look, settings, full screen, power
#    larp-menu power      only restart / shut down
#    larp-menu rices      only the list of rices
#    larp-menu keys       the keyboard shortcuts
#    larp-menu clipboard  the clipboard history (Super+C)
#    larp-menu calendar   a calendar under the clock (click the clock of the bar; again: closes it)
#  Every rice gets it (the protected base binds it); a rice's bar can open it with "larp-menu".
# =============================================================================
set -u
BIN="$HOME/.local/bin"
# The calendar (a click on the clock): a second click closes it
if [ "${1:-}" = calendar ]; then
  pkill -f 'yad --calendar --title=LARP Calendar' && exit 0
  exec yad --calendar --title="LARP Calendar" --class=larp-calendar --show-weeks --no-buttons \
    --close-on-unfocus --width=340 --height=300 --date-format="%A %d %B %Y" >/dev/null 2>&1
fi
# A second click on the button (or Super+Escape again) closes the menu
if pgrep -x rofi >/dev/null || pgrep -x wofi >/dev/null; then pkill -x rofi; pkill -x wofi; exit 0; fi
THEME="$HOME/.local/share/wsl-desktop/box/desktop/menu.rasi"
RICE_THEME="$HOME/.config/rofi/larp-menu.rasi"          # a rice's own (assets/rofi/larp-menu.rasi)
[ -f "$RICE_THEME" ] && THEME="$RICE_THEME"

# icon <name>…: the first of these icons the icon theme has (Papirus), else the first
icon() {
  local n
  for n in "$@"; do
    compgen -G "/usr/share/icons/Papirus/64x64/apps/$n.svg" >/dev/null && { echo "$n"; return; }
  done
  echo "$1"
}

# grid <prompt> <columns> <lines> <label|icon>…: a grid of icons, prints the chosen label
grid() {
  local prompt="$1" cols="$2" lines="$3" e; shift 3
  if command -v rofi >/dev/null; then
    for e in "$@"; do printf '%s\0icon\x1f%s\n' "${e%%|*}" "${e#*|}"; done |
      rofi -dmenu -i -show-icons -p "$prompt" -theme "$THEME" \
           -theme-str "listview { columns: $cols; lines: $lines; }" 2>/dev/null
  else
    for e in "$@"; do printf '%s\n' "${e%%|*}"; done | wofi --dmenu --insensitive --prompt "$prompt" 2>/dev/null
  fi
}
# list <prompt> <width>: one line of stdin, as a plain list
list() {
  if command -v rofi >/dev/null; then
    rofi -dmenu -i -p "$1" -theme "$THEME" -theme-str "window { width: $2px; } listview { columns: 1; lines: 12; }
      element { orientation: horizontal; padding: 7px 10px; } element-text { horizontal-align: 0; }" 2>/dev/null
  else wofi --dmenu --insensitive --prompt "$1" --width "$2" 2>/dev/null; fi
}

in_terminal() { # a command in a terminal that stays open (to read what it did)
  local cmd="$1; echo; echo 'Press Enter to close.'; read -r _"
  if [ -x "$BIN/larp-terminal" ]; then "$BIN/larp-terminal" --title=LARP -e sh -c "$cmd" >/dev/null 2>&1 &
  elif command -v ghostty >/dev/null; then ghostty --title=LARP -e sh -c "$cmd" >/dev/null 2>&1 &
  else foot --title LARP sh -c "$cmd" >/dev/null 2>&1 & fi
}

keys() {
  printf '%s\n' \
    "Super+Enter          terminal" \
    "Super / Super+A      Activities / all the apps · Alt+F2, Super+R: launcher" \
    "Super+S              quick settings (its gear: Settings)" \
    "Super+Escape         this menu" \
    "Title bar            drag: move · double-click: maximize · buttons: hide, maximize, close" \
    "Window edges         drag them to resize" \
    "Super+Left / Right   window on the left / right half of the screen" \
    "Super+Up             maximize (again: back)" \
    "Super+Down           back to its size, else hide it" \
    "Super+G              arrange the windows side by side / in a grid" \
    "Super+D              show the desktop (again: the windows come back)" \
    "Super+Q              close the window" \
    "Super+H              hide the window · Super+Shift+H: bring one back" \
    "Super+T              free (floating) or tiled windows" \
    "Super+V              this window free or tiled" \
    "Super+Tab, Alt+Tab   next window (Alt+Shift+Tab: previous)" \
    "Super+C              clipboard history" \
    "Print                screenshot of a zone (Shift: screen, Alt: window) into Pictures/Screenshots" \
    "Super+F11            LARP full screen on/off" \
    "Super+1…9            workspace 1…9 · Super+Shift+1…9: send the window there" \
    "Super+mouse          left: move a window · right: resize it" \
    "Ctrl+C / Ctrl+V      copy / paste in the terminal (shared with Windows)" \
    "Super+M              the last notification again" \
    "Super+Shift+M        leave Hyprland (it starts again)" \
    "(Alt works instead of Super for Enter, Escape and F11; Alt+D: launcher)" | list "Keyboard shortcuts" 760 >/dev/null
}

rices() {
  local choice id
  if [ ! -x "$BIN/rice" ]; then   # rices come with the Ricing extension (decision 0017)
    notify-send -a LARP "Jade & Tide" "Other looks (rices) come with the Ricing extension." 2>/dev/null
    return
  fi
  choice=$( { bash "$BIN/rice" list 2>/dev/null | sed 's/^\* /● /'; echo "  Make a rice with an AI…"; } |
            list "Look of the desktop (● = current)" 640)
  [ -n "$choice" ] || return
  case "$choice" in
    *"Make a rice"*) exec bash "$BIN/rice" make ;;
    *) id=$(printf '%s' "$choice" | sed 's/^[● ] *//' | awk '{print $1}')
       [ -n "$id" ] && in_terminal "rice apply $id" ;;
  esac
}

power() { # Ubuntu's power menu, for a desktop in a window: Windows keeps sleep, lock and its own shutdown
  case "$(grid "LARP" 3 1 "Close the window|window-close" "Restart the desktop|view-refresh" \
               "Shut down LARP|system-shutdown")" in
    # the desktop keeps running in WSL: opening LARP again shows it as it was, at once
    "Close the window") "$BIN/larp-bridge" notify quit >/dev/null 2>&1 ;;
    "Restart the desktop") hyprctl dispatch 'hl.dsp.exit()' >/dev/null ;;
    # the apps close, then the window; WSL stops the instance a little later
    "Shut down LARP") "$BIN/larp-bridge" notify quit >/dev/null 2>&1; sleep 0.5; hyprctl dispatch 'hl.dsp.exit()' >/dev/null ;;
  esac
}

clipboard() {
  local choice
  choice=$(cliphist list 2>/dev/null | list "Clipboard history" 720)
  [ -n "$choice" ] && printf '%s' "$choice" | cliphist decode | wl-copy
}

case "${1:-}" in
  clipboard) clipboard; exit ;;
  power) power; exit ;;
  rices) rices; exit ;;
  keys) keys; exit ;;
esac

MAKE=""; [ -x "$BIN/rice" ] && MAKE=1    # rices come with the Ricing extension
case "$(grid "LARP" 4 5 \
    "Apps|$(icon appgrid xfce4-appfinder)" "Terminal|$(icon utilities-terminal)" \
    "Files|$(icon system-file-manager org.xfce.thunar)" "Web browser|$(icon firefox web-browser)" \
    "Text editor|$(icon org.gnome.TextEditor accessories-text-editor)" "Arrange windows|$(icon x-tile mosaic preferences-system-windows)" \
    "Hidden windows|$(icon multitasking-view deepin-multitasking-view window_list)" "Show desktop|$(icon user-desktop preferences-desktop-wallpaper desktop)" \
    "Close all windows|$(icon xfce4-session window-close application-exit system-log-out)" "Free or tiled|$(icon preferences-system-windows kwin)" \
    "Clipboard|$(icon clipit xfce4-clipman-plugin gpaste)" "Screenshot|$(icon applets-screenshooter org.xfce.screenshooter)" \
    "Pick a color|$(icon gcolor3 kcolorchooser colorpicker)" "Change the look|$(icon preferences-desktop-theme-global preferences-desktop-theme)" \
    "App theme|$(icon preferences-desktop-theme-applications gtk-theme-config)" "Settings|$(icon preferences-system org.gnome.Settings gnome-control-center)" \
    "Shortcuts|$(icon khotkeys key_bindings preferences-desktop-keyboard-shortcuts)" "Full screen|$(icon preferences-desktop-display display)" \
    "Power|$(icon system-shutdown)" ${MAKE:+"Make a rice|$(icon applications-graphics preferences-desktop-color gimp)"})" in
  "Apps") exec "$BIN/larp-run" launcher ;;
  "Terminal") exec "$BIN/larp-run" terminal ;;
  "Files") exec "$BIN/larp-run" files ;;
  "Web browser") exec "$BIN/larp-run" browser ;;
  "Text editor") exec "$BIN/larp-run" editor ;;
  "Arrange windows") exec "$BIN/larp-windows" arrange ;;
  "Hidden windows") exec "$BIN/larp-windows" restore ;;
  "Free or tiled") exec "$BIN/larp-windows" mode toggle ;;
  "Show desktop") exec "$BIN/larp-windows" desktop ;;
  "Close all windows") exec "$BIN/larp-windows" close-all ;;
  "Clipboard") clipboard ;;
  "Screenshot") sleep 0.3; exec hyprshot -m region -o "$HOME/Pictures/Screenshots" ;;
  "Pick a color") sleep 0.3; c=$(hyprpicker -a 2>/dev/null) && notify-send -a LARP "Color copied" "$c" ;;
  "Change the look") rices ;;
  "App theme") exec nwg-look ;;
  "Settings") exec "$BIN/larp-settings" ;;
  "Shortcuts") keys ;;
  "Full screen") "$BIN/larp-bridge" notify fullscreen >/dev/null ;;
  "Power") power ;;
  "Make a rice") exec bash "$BIN/rice" make ;;
esac

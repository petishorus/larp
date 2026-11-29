#!/usr/bin/env bash
# =============================================================================
#  LARP Full — larp-menu: the LARP menu (Super+Escape, or the LARP button of the bar)
#    larp-menu            a start menu: apps, windows, change the look, settings, full screen, power
#    larp-menu power      only restart / shut down
#    larp-menu rices      only the list of rices
#    larp-menu keys       the keyboard shortcuts
#    larp-menu clipboard  the clipboard history (Super+C)
#  Every rice gets it (the protected base binds it); a rice's bar can open it with "larp-menu".
# =============================================================================
set -u
BIN="$HOME/.local/bin"
# A second click on the button (or Super+Escape again) closes the menu
if pgrep -x rofi >/dev/null || pgrep -x wofi >/dev/null; then pkill -x rofi; pkill -x wofi; exit 0; fi
SETTINGS="$HOME/.config/wsl-desktop/full/settings.lua"
THEME="$HOME/.local/share/wsl-desktop/linux/full/menu.rasi"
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
  if command -v ghostty >/dev/null; then ghostty --title=LARP -e sh -c "$cmd" >/dev/null 2>&1 &
  else kitty --title "LARP" sh -c "$cmd" >/dev/null 2>&1 & fi
}

keys() {
  printf '%s\n' \
    "Super+Enter          terminal" \
    "Super+D              apps" \
    "Super+Escape         this menu" \
    "Title bar            drag: move · double-click: maximize · buttons: hide, maximize, close" \
    "Window edges         drag them to resize" \
    "Super+Left / Right   window on the left / right half of the screen" \
    "Super+Up             maximize (again: back)" \
    "Super+Down           back to its size, else hide it" \
    "Super+G              arrange the windows side by side / in a grid" \
    "Super+Q              close the window" \
    "Super+H              hide the window · Super+Shift+H: bring one back" \
    "Super+T              free (floating) or tiled windows" \
    "Super+V              this window free or tiled" \
    "Super+Tab            next window" \
    "Super+C              clipboard history" \
    "Print                screenshot of a zone (Shift+Print: whole screen) into Pictures" \
    "Super+F11            full screen of LARP Full on/off" \
    "Super+1…9            workspace 1…9 · Super+Shift+1…9: send the window there" \
    "Super+mouse          left: move a window · right: resize it" \
    "Ctrl+C / Ctrl+V      copy / paste in the terminal (shared with Windows)" \
    "Super+M              leave Hyprland (it starts again)" \
    "(Alt works instead of Super for Enter, D, Escape and F11)" | list "Keyboard shortcuts" 760 >/dev/null
}

rices() {
  local choice id
  choice=$( { bash "$BIN/rice" list 2>/dev/null | sed 's/^\* /● /'; echo "  New rice…  (in a terminal)"; } |
            list "Look of the desktop (● = current)" 640)
  [ -n "$choice" ] || return
  case "$choice" in
    *"New rice…"*) in_terminal "echo 'rice new <name>   then   rice apply <name>   (docs: ~/.local/share/wsl-desktop/docs/RICES-FULL.md)'; exec bash" ;;
    *) id=$(printf '%s' "$choice" | sed 's/^[● ] *//' | awk '{print $1}')
       [ -n "$id" ] && in_terminal "rice apply $id" ;;
  esac
}

power() {
  case "$(grid "LARP Full" 3 1 "Restart the desktop|view-refresh" "Restart the VM|system-reboot" \
               "Shut down|system-shutdown")" in
    "Restart the desktop") hyprctl dispatch 'hl.dsp.exit()' >/dev/null ;;
    "Restart the VM") systemctl reboot ;;
    "Shut down") systemctl poweroff ;;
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

case "$(grid "LARP" 4 5 \
    "Apps|$(icon xfce4-appfinder applications-all start-here)" "Terminal|$(icon utilities-terminal)" \
    "Files|$(icon system-file-manager org.xfce.thunar)" "Web browser|$(icon firefox web-browser)" \
    "Text editor|$(icon org.xfce.mousepad accessories-text-editor)" "Arrange windows|$(icon preferences-system-windows kwin)" \
    "Hidden windows|$(icon preferences-system-windows-actions window-duplicate kwin)" "Free or tiled|$(icon preferences-desktop-display kscreen preferences-system-windows)" \
    "Clipboard|$(icon clipit diodon gpaste edit-paste)" "Screenshot|$(icon applets-screenshooter org.xfce.screenshooter)" \
    "Pick a color|$(icon gcolor3 kcolorchooser color-picker color-select)" "Change the look|$(icon preferences-desktop-theme)" \
    "App theme|$(icon nwg-look preferences-desktop-color gtk-theme-config preferences-desktop-theme)" "Keyboard layout|$(icon preferences-desktop-keyboard)" \
    "Shortcuts|$(icon preferences-desktop-keyboard-shortcuts)" "Full screen|$(icon view-fullscreen preferences-desktop-display)" \
    "Power|$(icon system-shutdown)")" in
  "Apps") exec "$BIN/larp-run" launcher ;;
  "Terminal") exec "$BIN/larp-run" terminal ;;
  "Files") exec "$BIN/larp-run" files ;;
  "Web browser") exec "$BIN/larp-run" browser ;;
  "Text editor") exec "$BIN/larp-run" editor ;;
  "Arrange windows") exec "$BIN/larp-windows" arrange ;;
  "Hidden windows") exec "$BIN/larp-windows" restore ;;
  "Free or tiled") exec "$BIN/larp-windows" mode toggle ;;
  "Clipboard") clipboard ;;
  "Screenshot") sleep 0.3; exec hyprshot -m region -o "$HOME/Pictures" ;;
  "Pick a color") sleep 0.3; c=$(hyprpicker -a 2>/dev/null) && notify-send -a LARP "Color copied" "$c" ;;
  "Change the look") rices ;;
  "App theme") exec nwg-look ;;
  "Keyboard layout") exec "$BIN/larp-run" editor "$SETTINGS" ;;
  "Shortcuts") keys ;;
  "Full screen") "$BIN/larp-bridge" notify fullscreen >/dev/null ;;
  "Power") power ;;
esac

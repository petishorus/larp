#!/usr/bin/env bash
# =============================================================================
#  LARP Full — larp-menu: the LARP menu (Super+Escape, or the LARP button of the bar)
#    larp-menu            apps, change the look, settings, full screen, restart, shut down
#    larp-menu power      only restart / shut down
#    larp-menu rices      only the list of rices
#    larp-menu keys       the keyboard shortcuts
#    larp-menu clipboard  the clipboard history (Super+C)
#  Every rice gets it (the protected base binds it); a rice's bar can open it with "larp-menu".
# =============================================================================
set -u
BIN="$HOME/.local/bin"
# A second click on the button (or Super+Escape again) closes the menu
if pgrep -x wofi >/dev/null; then pkill -x wofi; exit 0; fi
SETTINGS="$HOME/.config/wsl-desktop/full/settings.lua"

pick() { # pick <prompt> <lines…>: the chosen line (empty if cancelled)
  local prompt="$1"; shift
  printf '%s\n' "$@" | wofi --dmenu --insensitive --prompt "$prompt" --width 420 --lines $(( $# + 1 )) 2>/dev/null
}

in_terminal() { # a command in a terminal that stays open (to read what it did)
  kitty --title "LARP" sh -c "$1; echo; echo 'Press Enter to close.'; read -r _" >/dev/null 2>&1 &
}

keys() {
  pick "Keyboard shortcuts (Alt works for Enter, D, F11)" \
    "Super+Enter        terminal" \
    "Super+D            apps" \
    "Super+Escape       LARP menu" \
    "Super+Q            close the window" \
    "Super+H            hide the window     Super+Shift+H   bring a hidden window back" \
    "Super+T            free (floating) or tiled windows" \
    "Super+C            clipboard history" \
    "Print              screenshot of a zone (Shift+Print: whole screen) into Pictures" \
    "Super+V            this window free or tiled" \
    "Super+F11          full screen of LARP Full on/off" \
    "Super+arrows       move the focus" \
    "Super+1…9          workspace 1…9" \
    "Super+Shift+1…9    send the window to workspace 1…9" \
    "Super+left mouse   move a window      Super+right mouse   resize it" \
    "Window edges       drag them to resize" \
    "Ctrl+C / Ctrl+V    copy / paste in the terminal (shared with Windows)" \
    "Super+M            leave Hyprland (it starts again)" >/dev/null
}

rices() {
  local list choice id
  mapfile -t list < <(bash "$BIN/rice" list 2>/dev/null | sed 's/^\* /● /; s/^  /  /')
  [ ${#list[@]} -gt 0 ] || return
  choice=$(pick "Look of the desktop (● = current)" "${list[@]}" "  New rice…  (in a terminal)")
  [ -n "$choice" ] || return
  case "$choice" in
    *"New rice…"*) in_terminal "echo 'rice new <name>   then   rice apply <name>   (docs: ~/.local/share/wsl-desktop/docs/RICES-FULL.md)'; exec bash" ;;
    *) id=$(printf '%s' "$choice" | sed 's/^[● ] *//' | awk '{print $1}')
       [ -n "$id" ] && in_terminal "rice apply $id" ;;
  esac
}

power() {
  case "$(pick "LARP Full" "Restart the desktop" "Restart the VM" "Shut down the VM (closes LARP Full)")" in
    "Restart the desktop") hyprctl dispatch 'hl.dsp.exit()' >/dev/null ;;
    "Restart the VM") systemctl reboot ;;
    "Shut down"*) systemctl poweroff ;;
  esac
}

clipboard() {
  local choice
  choice=$(cliphist list 2>/dev/null | wofi --dmenu --insensitive --prompt "Clipboard history" --width 640 2>/dev/null)
  [ -n "$choice" ] && printf '%s' "$choice" | cliphist decode | wl-copy
}

case "${1:-}" in
  clipboard) clipboard; exit ;;
  power) power; exit ;;
  rices) rices; exit ;;
  keys) keys; exit ;;
esac

case "$(pick "LARP" "Apps" "Terminal" "Files" "Web browser" "Text editor" \
             "Hidden windows" "Windows: free or tiled" "Clipboard history" "Screenshot of a zone" "Pick a color" \
             "Change the look (rices)" "Appearance of apps (GTK theme, fonts)" "Keyboard layout" \
             "Keyboard shortcuts" "Full screen on/off" "Restart or shut down…")" in
  "Apps") exec "$BIN/larp-run" launcher ;;
  "Terminal") exec "$BIN/larp-run" terminal ;;
  "Files") exec "$BIN/larp-run" files ;;
  "Web browser") exec "$BIN/larp-run" browser ;;
  "Text editor") exec "$BIN/larp-run" editor ;;
  "Hidden windows") exec "$BIN/larp-windows" restore ;;
  "Windows: free or tiled") exec "$BIN/larp-windows" mode toggle ;;
  "Clipboard history") clipboard ;;
  "Screenshot of a zone") sleep 0.3; exec hyprshot -m region -o "$HOME/Pictures" ;;
  "Pick a color") sleep 0.3; c=$(hyprpicker -a 2>/dev/null) && notify-send -a LARP "Color copied" "$c" ;;
  "Change the look"*) rices ;;
  "Appearance of apps"*) exec nwg-look ;;
  "Keyboard layout") exec "$BIN/larp-run" editor "$SETTINGS" ;;
  "Keyboard shortcuts") keys ;;
  "Full screen on/off") "$BIN/larp-bridge" notify fullscreen >/dev/null ;;
  "Restart or shut down…") power ;;
esac

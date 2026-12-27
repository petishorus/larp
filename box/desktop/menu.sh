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
# French or English, as Settings › Region & Language (LANG): t "English" "Français"
case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in fr*) FR=1 ;; *) FR="" ;; esac
t() { if [ -n "$FR" ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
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
  local prompt="$1" cols="$2" lines="$3" e hint=""; shift 3
  [ -n "$FR" ] && hint="entry { placeholder: \"Chercher…\"; }"
  if command -v rofi >/dev/null; then
    for e in "$@"; do printf '%s\0icon\x1f%s\n' "${e%%|*}" "${e#*|}"; done |
      rofi -dmenu -i -show-icons -p "$prompt" -theme "$THEME" \
           -theme-str "listview { columns: $cols; lines: $lines; } $hint" 2>/dev/null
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
  local cmd="$1; echo; echo '$(t "Press Enter to close." "Appuie sur Entrée pour fermer.")'; read -r _"
  if [ -x "$BIN/larp-terminal" ]; then "$BIN/larp-terminal" --title=LARP -e sh -c "$cmd" >/dev/null 2>&1 &
  elif command -v ghostty >/dev/null; then ghostty --title=LARP -e sh -c "$cmd" >/dev/null 2>&1 &
  else foot --title LARP sh -c "$cmd" >/dev/null 2>&1 & fi
}

keys() {
  if [ -n "$FR" ]; then
    printf '%s\n' \
      "Super+Entrée         terminal (Ctrl+Alt+T aussi) · Super+E : fichiers" \
      "Super / Super+A      Activités / toutes les applis · Alt+F2, Super+R : lanceur" \
      "Super+S              réglages rapides (sa roue dentée : Paramètres)" \
      "Super+Échap          ce menu" \
      "Barre de titre       glisser : déplacer · double-clic : agrandir · boutons : masquer, agrandir, fermer" \
      "Bords des fenêtres   les tirer pour redimensionner" \
      "Super+Gauche/Droite  fenêtre sur la moitié gauche / droite de l'écran" \
      "Super+Haut           agrandir (encore : retour)" \
      "Super+Bas            revenir à sa taille, sinon la masquer" \
      "Super+G              ranger les fenêtres côte à côte / en grille" \
      "Super+D              afficher le bureau (encore : les fenêtres reviennent)" \
      "Super+Q, Alt+F4      fermer la fenêtre" \
      "Super+H, Super+Bas   masquer la fenêtre (Windows peut garder Super+H pour la dictée) · Super+Maj+H : en ramener une" \
      "Super+T              fenêtres libres (flottantes) ou en mosaïque" \
      "Super+V              cette fenêtre libre ou en mosaïque" \
      "Super+Tab, Alt+Tab   fenêtre suivante (Alt+Maj+Tab : précédente)" \
      "Super+C              historique du presse-papiers" \
      "Impr. écran          capture d'une zone (Maj : l'écran, Alt : la fenêtre) dans Pictures/Screenshots" \
      "Super+F11            LARP en plein écran ou non" \
      "Super+1…9            bureau 1…9 · Super+Maj+1…9 : y envoyer la fenêtre" \
      "Super+Page préc./suiv.  bureau d'avant / d'après (Ctrl+Alt+Gauche / Droite aussi) · avec Maj : y emmener la fenêtre" \
      "Super+souris         gauche : déplacer une fenêtre · droite : la redimensionner" \
      "Ctrl+C / Ctrl+V      copier / coller dans le terminal (partagé avec Windows)" \
      "Super+M              notifications et calendrier" \
      "Super+Maj+M          quitter Hyprland (il redémarre)" \
      "(Alt marche à la place de Super pour Entrée, Échap et F11 ; Alt+D : lanceur)" | list "Raccourcis clavier" 820 >/dev/null
    return
  fi
  printf '%s\n' \
    "Super+Enter          terminal (Ctrl+Alt+T too) · Super+E: files" \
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
    "Super+Q, Alt+F4      close the window" \
    "Super+H, Super+Down  hide the window (Windows may keep Super+H for dictation) · Super+Shift+H: bring one back" \
    "Super+T              free (floating) or tiled windows" \
    "Super+V              this window free or tiled" \
    "Super+Tab, Alt+Tab   next window (Alt+Shift+Tab: previous)" \
    "Super+C              clipboard history" \
    "Print                screenshot of a zone (Shift: screen, Alt: window) into Pictures/Screenshots" \
    "Super+F11            LARP full screen on/off" \
    "Super+1…9            workspace 1…9 · Super+Shift+1…9: send the window there" \
    "Super+Page Up/Down   workspace before / after (Ctrl+Alt+Left / Right too) · with Shift: take the window there" \
    "Super+mouse          left: move a window · right: resize it" \
    "Ctrl+C / Ctrl+V      copy / paste in the terminal (shared with Windows)" \
    "Super+M              notifications and calendar" \
    "Super+Shift+M        leave Hyprland (it starts again)" \
    "(Alt works instead of Super for Enter, Escape and F11; Alt+D: launcher)" | list "Keyboard shortcuts" 760 >/dev/null
}

rices() {
  local choice id
  if [ ! -x "$BIN/rice" ]; then   # rices come with the Ricing extension (decision 0017)
    notify-send -a LARP "Jade & Tide" "$(t "Other looks (rices) come with the Ricing extension." "Les autres looks (rices) viennent avec l'extension Ricing.")" 2>/dev/null
    return
  fi
  choice=$( { bash "$BIN/rice" list 2>/dev/null | sed 's/^\* /● /'; echo "  $(t "Make a rice with an AI…" "Faire un rice avec une IA…")"; } |
            list "$(t "Look of the desktop (● = current)" "Look du bureau (● = actuel)")" 640)
  [ -n "$choice" ] || return
  case "$choice" in
    *"Make a rice"*|*"Faire un rice"*) exec bash "$BIN/rice" make ;;
    *) id=$(printf '%s' "$choice" | sed 's/^[● ] *//' | awk '{print $1}')
       [ -n "$id" ] && in_terminal "rice apply $id" ;;
  esac
}

power() { # Ubuntu's power menu, for a desktop in a window: Windows keeps sleep, lock and its own shutdown
  local close restart down
  close=$(t "Close the window" "Fermer la fenêtre"); restart=$(t "Restart the desktop" "Redémarrer le bureau")
  down=$(t "Shut down LARP" "Éteindre LARP")
  case "$(grid "LARP" 3 1 "$close|window-close" "$restart|view-refresh" "$down|system-shutdown")" in
    # the desktop keeps running in WSL: opening LARP again shows it as it was, at once
    "$close") "$BIN/larp-bridge" notify quit >/dev/null 2>&1 ;;
    "$restart") hyprctl dispatch 'hl.dsp.exit()' >/dev/null ;;
    # the apps close, then the window; WSL stops the instance a little later
    "$down") "$BIN/larp-bridge" notify quit >/dev/null 2>&1; sleep 0.5; hyprctl dispatch 'hl.dsp.exit()' >/dev/null ;;
  esac
}

clipboard() {
  local choice
  choice=$(cliphist list 2>/dev/null | list "$(t "Clipboard history" "Historique du presse-papiers")" 720)
  [ -n "$choice" ] && printf '%s' "$choice" | cliphist decode | wl-copy
}

case "${1:-}" in
  clipboard) clipboard; exit ;;
  power) power; exit ;;
  rices) rices; exit ;;
  keys) keys; exit ;;
esac

MAKE=""; [ -x "$BIN/rice" ] && MAKE=1    # rices come with the Ricing extension
# The entries: their words in the language of LARP, matched back below
A_APPS=$(t Apps Applications); A_TERM=Terminal; A_FILES=$(t Files Fichiers); A_WEB=$(t "Web browser" "Navigateur web")
A_EDIT=$(t "Text editor" "Éditeur de texte"); A_ARR=$(t "Arrange windows" "Ranger les fenêtres"); A_HID=$(t "Hidden windows" "Fenêtres masquées")
A_DESK=$(t "Show desktop" "Afficher le bureau"); A_CLOSE=$(t "Close all windows" "Fermer toutes les fenêtres"); A_MODE=$(t "Free or tiled" "Libres ou en mosaïque")
A_CLIP=$(t Clipboard Presse-papiers); A_SHOT=$(t Screenshot "Capture d'écran"); A_PICK=$(t "Pick a color" "Pipette")
A_LOOK=$(t "Change the look" "Changer de look"); A_THEME=$(t "App theme" "Thème des applis"); A_SET=$(t Settings Paramètres)
A_KEYS=$(t Shortcuts Raccourcis); A_FULL=$(t "Full screen" "Plein écran"); A_POWER=$(t Power Alimentation); A_MAKE="Make a rice"
case "$(grid "LARP" 4 5 \
    "$A_APPS|$(icon appgrid xfce4-appfinder)" "$A_TERM|$(icon utilities-terminal)" \
    "$A_FILES|$(icon system-file-manager org.xfce.thunar)" "$A_WEB|$(icon firefox web-browser)" \
    "$A_EDIT|$(icon org.gnome.TextEditor accessories-text-editor)" "$A_ARR|$(icon x-tile mosaic preferences-system-windows)" \
    "$A_HID|$(icon multitasking-view deepin-multitasking-view window_list)" "$A_DESK|$(icon user-desktop preferences-desktop-wallpaper desktop)" \
    "$A_CLOSE|$(icon xfce4-session window-close application-exit system-log-out)" "$A_MODE|$(icon preferences-system-windows kwin)" \
    "$A_CLIP|$(icon clipit xfce4-clipman-plugin gpaste)" "$A_SHOT|$(icon applets-screenshooter org.xfce.screenshooter)" \
    "$A_PICK|$(icon gcolor3 kcolorchooser colorpicker)" "$A_LOOK|$(icon preferences-desktop-theme-global preferences-desktop-theme)" \
    "$A_THEME|$(icon preferences-desktop-theme-applications gtk-theme-config)" "$A_SET|$(icon preferences-system org.gnome.Settings gnome-control-center)" \
    "$A_KEYS|$(icon khotkeys key_bindings preferences-desktop-keyboard-shortcuts)" "$A_FULL|$(icon preferences-desktop-display display)" \
    "$A_POWER|$(icon system-shutdown)" ${MAKE:+"$A_MAKE|$(icon applications-graphics preferences-desktop-color gimp)"})" in
  "$A_APPS") exec "$BIN/larp-run" launcher ;;
  "$A_TERM") exec "$BIN/larp-run" terminal ;;
  "$A_FILES") exec "$BIN/larp-run" files ;;
  "$A_WEB") exec "$BIN/larp-run" browser ;;
  "$A_EDIT") exec "$BIN/larp-run" editor ;;
  "$A_ARR") exec "$BIN/larp-windows" arrange ;;
  "$A_HID") exec "$BIN/larp-windows" restore ;;
  "$A_MODE") exec "$BIN/larp-windows" mode toggle ;;
  "$A_DESK") exec "$BIN/larp-windows" desktop ;;
  "$A_CLOSE") exec "$BIN/larp-windows" close-all ;;
  "$A_CLIP") clipboard ;;
  "$A_SHOT") sleep 0.3; exec hyprshot -m region -o "$HOME/Pictures/Screenshots" ;;
  "$A_PICK") sleep 0.3; c=$(hyprpicker -a 2>/dev/null) && notify-send -a LARP "$(t "Color copied" "Couleur copiée")" "$c" ;;
  "$A_LOOK") rices ;;
  "$A_THEME") exec nwg-look ;;
  "$A_SET") exec "$BIN/larp-settings" ;;
  "$A_KEYS") keys ;;
  "$A_FULL") "$BIN/larp-bridge" notify fullscreen >/dev/null ;;
  "$A_POWER") power ;;
  "$A_MAKE") exec bash "$BIN/rice" make ;;
esac

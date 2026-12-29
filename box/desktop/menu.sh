#!/usr/bin/env bash
# =============================================================================
#  Nakaniwa — naka-menu: the Nakaniwa menu (Super+Escape, or the Nakaniwa button of the bar)
#    naka-menu            a start menu: apps, windows, change the look, settings, full screen, power
#    naka-menu power      only restart / shut down
#    naka-menu rices      only the list of rices
#    naka-menu keys       the keyboard shortcuts
#    naka-menu clipboard  the clipboard history (Super+C)
#    naka-menu calendar   a calendar under the clock (click the clock of the bar; again: closes it)
#  Every rice gets it (the protected base binds it); a rice's bar can open it with "naka-menu".
# =============================================================================
set -u
BIN="$HOME/.local/bin"
# French or English, as Settings › Region & Language (LANG): t "English" "Français"
case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in fr*) FR=1 ;; *) FR="" ;; esac
t() { if [ -n "$FR" ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
# The calendar (a click on the clock): a second click closes it
if [ "${1:-}" = calendar ]; then
  pkill -f 'yad --calendar --title=Nakaniwa Calendar' && exit 0
  exec yad --calendar --title="Nakaniwa Calendar" --class=naka-calendar --show-weeks --no-buttons \
    --close-on-unfocus --width=340 --height=300 --date-format="%A %d %B %Y" >/dev/null 2>&1
fi
# A second click on the button (or Super+Escape again) closes the menu
if pgrep -x rofi >/dev/null || pgrep -x wofi >/dev/null; then pkill -x rofi; pkill -x wofi; exit 0; fi
THEME="$HOME/.local/share/nakaniwa/box/desktop/menu.rasi"
RICE_THEME="$HOME/.config/rofi/naka-menu.rasi"          # a rice's own (assets/rofi/naka-menu.rasi)
[ -f "$RICE_THEME" ] || RICE_THEME="$HOME/.config/rofi/larp-menu.rasi"   # its name in a rice from before 3.0.0
[ -f "$RICE_THEME" ] && THEME="$RICE_THEME"

ICONS="$HOME/.local/share/nakaniwa/box/desktop/icons"   # Nakaniwa's own (tools/make-menu-icons.py)
# For every menu: the logo, the hint in French. One -theme-str for each: rofi takes two strings on
# one line for a single one, and drops both.
SKIN=(-theme-str "icon-nakaniwa { filename: \"$ICONS/naka-mark.svg\"; }")
[ "${THEME##*/}" = larp-menu.rasi ] && SKIN+=(-theme-str "icon-larp { filename: \"$ICONS/naka-mark.svg\"; }")
[ -n "$FR" ] && SKIN+=(-theme-str 'entry { placeholder: "Chercher…"; }')

# grid <prompt> <columns> <lines> <label|icon>…: a grid of icons, prints the chosen label
grid() {
  local prompt="$1" cols="$2" lines="$3" e; shift 3
  if command -v rofi >/dev/null; then
    for e in "$@"; do printf '%s\0icon\x1f%s\n' "${e%%|*}" "$ICONS/${e#*|}.svg"; done |
      rofi -dmenu -i -show-icons -p "$prompt" -theme "$THEME" \
           -theme-str "listview { columns: $cols; lines: $lines; }" "${SKIN[@]}" 2>/dev/null
  else
    for e in "$@"; do printf '%s\n' "${e%%|*}"; done | wofi --dmenu --insensitive --prompt "$prompt" 2>/dev/null
  fi
}
# list <prompt> <width> [option…]: the lines of stdin, as a plain list (a tab: the second column)
list() {
  if command -v rofi >/dev/null; then
    rofi -dmenu -i -p "$1" -theme "$THEME" "${SKIN[@]}" -theme-str "window { width: $2px; } listview { columns: 1; lines: 13; spacing: 2px; }
      element { orientation: horizontal; padding: 7px 12px; children: [ element-text ]; }
      element-text { horizontal-align: 0; tab-stops: [ 190px ]; }" "${@:3}" 2>/dev/null
  else wofi --dmenu --insensitive --prompt "$1" --width "$2" 2>/dev/null; fi
}

in_terminal() { # a command in a terminal that stays open (to read what it did)
  local cmd="$1; echo; echo '$(t "Press Enter to close." "Appuie sur Entrée pour fermer.")'; read -r _"
  if [ -x "$BIN/naka-terminal" ]; then "$BIN/naka-terminal" --title=Nakaniwa -e sh -c "$cmd" >/dev/null 2>&1 &
  elif command -v ghostty >/dev/null; then ghostty --title=Nakaniwa -e sh -c "$cmd" >/dev/null 2>&1 &
  else foot --title Nakaniwa sh -c "$cmd" >/dev/null 2>&1 & fi
}

# columns [bold]: "key   what it does" on stdin, its two columns split by a tab (the key in bold)
columns() {
  if [ "${1:-}" = bold ]; then
    sed -E 's/&/\&amp;/g; s/</\&lt;/g; s/^(.*[^ ]) {2,}/<b>\1<\/b>\t/'
  else sed -E 's/^([●] | *)([^ ]+) {2,}/\1\2\t/'; fi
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
      "Super+F11            Nakaniwa en plein écran ou non" \
      "Super+1…9            bureau 1…9 · Super+Maj+1…9 : y envoyer la fenêtre" \
      "Super+Page préc./suiv.  bureau d'avant / d'après (Ctrl+Alt+Gauche / Droite aussi) · avec Maj : y emmener la fenêtre" \
      "Super+souris         gauche : déplacer une fenêtre · droite : la redimensionner" \
      "Ctrl+C / Ctrl+V      copier / coller dans le terminal (partagé avec Windows)" \
      "Super+M              notifications et calendrier" \
      "Super+Maj+M          quitter Hyprland (il redémarre)" \
      "(Alt marche à la place de Super pour Entrée, Échap et F11 ; Alt+D : lanceur)" | columns bold | list "Raccourcis clavier" 900 -markup-rows >/dev/null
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
    "Super+F11            Nakaniwa full screen on/off" \
    "Super+1…9            workspace 1…9 · Super+Shift+1…9: send the window there" \
    "Super+Page Up/Down   workspace before / after (Ctrl+Alt+Left / Right too) · with Shift: take the window there" \
    "Super+mouse          left: move a window · right: resize it" \
    "Ctrl+C / Ctrl+V      copy / paste in the terminal (shared with Windows)" \
    "Super+M              notifications and calendar" \
    "Super+Shift+M        leave Hyprland (it starts again)" \
    "(Alt works instead of Super for Enter, Escape and F11; Alt+D: launcher)" | columns bold | list "Keyboard shortcuts" 860 -markup-rows >/dev/null
}

rices() {
  local choice id
  if [ ! -x "$BIN/rice" ]; then   # rices come with the Ricing extension (decision 0017)
    notify-send -a Nakaniwa "Jade & Tide" "$(t "Other looks (rices) come with the Ricing extension." "Les autres looks (rices) viennent avec l'extension Ricing.")" 2>/dev/null
    return
  fi
  choice=$( { bash "$BIN/rice" list 2>/dev/null | sed 's/^\* /● /'; echo "  $(t "Make a rice with an AI…" "Faire un rice avec une IA…")"; } | columns |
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
  down=$(t "Shut down Nakaniwa" "Éteindre Nakaniwa")
  case "$(grid "Nakaniwa" 3 1 "$close|close" "$restart|restart" "$down|power")" in
    # the desktop keeps running in WSL: opening Nakaniwa again shows it as it was, at once
    "$close") "$BIN/naka-bridge" notify quit >/dev/null 2>&1 ;;
    "$restart") hyprctl dispatch 'hl.dsp.exit()' >/dev/null ;;
    # the apps close, then the window; WSL stops the instance a little later
    "$down") "$BIN/naka-bridge" notify quit >/dev/null 2>&1; sleep 0.5; hyprctl dispatch 'hl.dsp.exit()' >/dev/null ;;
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
# The entries: their words in the language of Nakaniwa, matched back below
A_APPS=$(t Apps Applications); A_TERM=Terminal; A_FILES=$(t Files Fichiers); A_WEB=$(t "Web browser" "Navigateur web")
A_EDIT=$(t "Text editor" "Éditeur de texte"); A_ARR=$(t "Arrange windows" "Ranger les fenêtres"); A_HID=$(t "Hidden windows" "Fenêtres masquées")
A_DESK=$(t "Show desktop" "Afficher le bureau"); A_CLOSE=$(t "Close all windows" "Tout fermer"); A_MODE=$(t "Free or tiled" "Libres ou mosaïque")
A_CLIP=$(t Clipboard Presse-papiers); A_SHOT=$(t Screenshot "Capture d'écran"); A_PICK=$(t "Pick a color" "Pipette")
A_LOOK=$(t "Change the look" "Changer de look"); A_THEME=$(t "App theme" "Thème des applis"); A_SET=$(t Settings Paramètres)
A_KEYS=$(t Shortcuts Raccourcis); A_FULL=$(t "Full screen" "Plein écran"); A_POWER=$(t Power Alimentation); A_MAKE="Make a rice"
# One row for each subject: programs, windows, tools, the look and Nakaniwa itself
case "$(grid "Nakaniwa" 5 4 \
    "$A_APPS|apps" "$A_TERM|terminal" "$A_FILES|files" "$A_WEB|web" "$A_EDIT|editor" \
    "$A_ARR|arrange" "$A_MODE|mode" "$A_HID|hidden" "$A_DESK|desktop" "$A_CLOSE|close-all" \
    "$A_SHOT|screenshot" "$A_CLIP|clipboard" "$A_PICK|pick" "$A_KEYS|keys" "$A_FULL|fullscreen" \
    "$A_LOOK|look" ${MAKE:+"$A_MAKE|make"} "$A_THEME|theme" "$A_SET|settings" "$A_POWER|power")" in
  "$A_APPS") exec "$BIN/naka-run" launcher ;;
  "$A_TERM") exec "$BIN/naka-run" terminal ;;
  "$A_FILES") exec "$BIN/naka-run" files ;;
  "$A_WEB") exec "$BIN/naka-run" browser ;;
  "$A_EDIT") exec "$BIN/naka-run" editor ;;
  "$A_ARR") exec "$BIN/naka-windows" arrange ;;
  "$A_HID") exec "$BIN/naka-windows" restore ;;
  "$A_MODE") exec "$BIN/naka-windows" mode toggle ;;
  "$A_DESK") exec "$BIN/naka-windows" desktop ;;
  "$A_CLOSE") exec "$BIN/naka-windows" close-all ;;
  "$A_CLIP") clipboard ;;
  "$A_SHOT") sleep 0.3; exec hyprshot -m region -o "$HOME/Pictures/Screenshots" ;;
  "$A_PICK") sleep 0.3; c=$(hyprpicker -a 2>/dev/null) && notify-send -a Nakaniwa "$(t "Color copied" "Couleur copiée")" "$c" ;;
  "$A_LOOK") rices ;;
  "$A_THEME") exec nwg-look ;;
  "$A_SET") exec "$BIN/naka-settings" ;;
  "$A_KEYS") keys ;;
  "$A_FULL") "$BIN/naka-bridge" notify fullscreen >/dev/null ;;
  "$A_POWER") power ;;
  "$A_MAKE") exec bash "$BIN/rice" make ;;
esac

#!/usr/bin/env bash
# description: mon rice (modifie cette ligne : elle s'affiche dans « rice list »)
# =============================================================================
#  Modèle de rice WSL Desktop — copie-le avec :  rice new <nom>
#  Puis applique-le avec :                       rice apply <nom>
#
#  Fonctionnement :
#   - rice_begin repart de la base (épurée façon macOS) (et efface ce qu'un rice précédent avait ajouté) ;
#   - tu modifies ensuite ce que tu veux ; tout ce qui est en commentaire est optionnel ;
#   - rice_end affiche le message de fin. Le bureau est rouvert avec l'icône WSL Desktop.
#
#  Outils disponibles (définis dans linux/lib.sh) :
#   apt_install <paquets…>                        installer des paquets
#   write_xsettings <gtk> <icônes> <police> <mono> thème, icônes, polices (échelle gérée)
#   write_xfwm <gtk> <police titres> ["a b c d"] ["CHM|"]  bordures, noms des espaces, boutons
#   set_wallpaper <image|dossier> [minutes]         fond d'écran (dossier = rotation)
#   autostart <nom> <commande>                     lancer un programme à chaque ouverture
#   on_first_session <id> <script>                 lancer un script une fois (session active)
#   shell_rc <<'EOF' … EOF                          prompt / alias du terminal
#   managed <chemin…>                               fichier à supprimer par « rice reset »
#   Variables : $HERE (ce dossier), $CFG (~/.config), $XF (réglages XFCE), $BIN, $SCALE
# =============================================================================
set -uo pipefail
HERE="${WSLD_RICE_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
. "${WSLD_ROOT:-$HOME/.local/share/wsl-desktop}/linux/lib.sh"

rice_begin template

# --- 1. Paquets (thèmes, icônes, outils) ------------------------------------------
# apt_install arc-theme plank picom

# --- 2. Thème, icônes, polices -------------------------------------------------------
# Thèmes disponibles : ls /usr/share/themes ~/.themes   |   Icônes : ls /usr/share/icons
# write_xsettings "Arc-Dark" "Papirus-Dark" "Inter 10" "JetBrains Mono 10"
# write_xfwm      "Arc-Dark" "Inter Bold 9" "web code chat music"

# --- 3. Fond d'écran ---------------------------------------------------------------------
# Mets une ou plusieurs images dans ce dossier, puis décommente :
# mkdir -p "$CFG/wallpapers/mon-rice"; cp "$HERE"/*.jpg "$CFG/wallpapers/mon-rice/"; managed "$CFG/wallpapers/mon-rice"
# set_wallpaper "$CFG/wallpapers/mon-rice/wallpaper.jpg"   # une image
# set_wallpaper "$CFG/wallpapers/mon-rice" 30              # ou un dossier, rotation toutes les 30 min

# --- 4. Effets et dock --------------------------------------------------------------------
# La base fournit déjà picom (arrondis, ombres) et le dock Plank. Pour changer les effets :
# cp "$HERE/picom.conf" "$CFG/picom/picom.conf"

# --- 5. Style fin (menus, couleurs) : CSS GTK ----------------------------------------------
# cp "$HERE/gtk.css" "$CFG/gtk-3.0/gtk.css"; managed "$CFG/gtk-3.0/gtk.css"

# --- 6. Terminal : prompt, alias ----------------------------------------------------------
# shell_rc <<'EOF'
# alias ll='ls -la'
# PS1='\[\e[35m\]\u@\h \[\e[36m\]\w\[\e[0m\] $ '
# EOF

rice_end

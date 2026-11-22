#!/usr/bin/env bash
# description: mon rice (modifie cette ligne : elle s'affiche dans « rice list »)
# =============================================================================
#  Modèle de rice WSL Desktop — copie-le avec :  rice new <nom>
#  Puis applique-le avec :                       rice apply <nom>
#
#  Fonctionnement :
#   - rice_begin repart de la base neutre (et efface ce qu'un rice précédent avait ajouté) ;
#   - tu modifies ensuite ce que tu veux ; tout ce qui est en commentaire est optionnel ;
#   - rice_end affiche le message de fin. Le bureau est rouvert avec l'icône WSL Desktop.
#
#  Outils disponibles (définis dans linux/lib.sh) :
#   apt_install <paquets…>                        installer des paquets
#   write_xsettings <gtk> <icônes> <police> <mono> thème, icônes, polices (échelle gérée)
#   write_xfwm <gtk> <police titres> ["a b c d"]   bordures de fenêtres + noms des 4 espaces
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

# --- 3. Fond d'écran (appliqué à la 1re ouverture du bureau) ----------------------------
# Mets une image dans ce dossier (ex. wallpaper.jpg) puis décommente :
# mkdir -p "$CFG/wallpapers/mon-rice"; cp "$HERE/wallpaper.jpg" "$CFG/wallpapers/mon-rice/"; managed "$CFG/wallpapers/mon-rice"
# cat > /tmp/wp.sh <<EOF
# #!/usr/bin/env bash
# for mon in \$(xrandr --listmonitors | awk 'NR>1{print \$4}'); do for ws in 0 1 2 3; do
#   xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor\$mon/workspace\$ws/last-image -n -t string -s "$CFG/wallpapers/mon-rice/wallpaper.jpg"
# done; done
# EOF
# on_first_session wallpaper /tmp/wp.sh

# --- 4. Effets et dock --------------------------------------------------------------------
# mkdir -p "$CFG/picom"; cp "$HERE/picom.conf" "$CFG/picom/"; managed "$CFG/picom"
# autostart picom "picom --config $CFG/picom/picom.conf"
# autostart plank 'sh -c "sleep 2; plank"'

# --- 5. Style fin (menus, couleurs) : CSS GTK ----------------------------------------------
# cp "$HERE/gtk.css" "$CFG/gtk-3.0/gtk.css"; managed "$CFG/gtk-3.0/gtk.css"

# --- 6. Terminal : prompt, alias ----------------------------------------------------------
# shell_rc <<'EOF'
# alias ll='ls -la'
# PS1='\[\e[35m\]\u@\h \[\e[36m\]\w\[\e[0m\] $ '
# EOF

rice_end

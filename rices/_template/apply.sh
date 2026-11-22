#!/usr/bin/env bash
# description: my rice (edit this line: it is shown by "rice list")
# =============================================================================
#  WSL Desktop rice template — copy it with:  rice new <name>
#  Then apply it with:                        rice apply <name>
#
#  How it works:
#   - rice_begin starts from the default look (and removes what a previous rice added);
#   - then change whatever you want below; every commented block is optional;
#   - rice_end prints the final message. Reopen the desktop with the WSL Desktop icon.
#
#  Available helpers (defined in linux/lib.sh):
#   apt_install <packages…>                        install packages
#   write_xsettings <gtk> <icons> <font> <mono>     theme, icons, fonts (scaling handled)
#   write_xfwm <gtk> <title font> ["a b c d"] ["CHM|"]  window borders, workspace names, buttons
#   set_wallpaper <image|folder> [minutes]          wallpaper (folder = random rotation)
#   autostart <name> <command>                      run something every time the desktop opens
#   on_first_session <id> <script>                  run a script once, in the next desktop session
#   shell_rc <<'EOF' … EOF                          terminal prompt / aliases
#   set_session <command>                           other window manager (e.g. i3, bspwm); default XFCE
#   managed <path…>                                 file to remove on "rice reset"
#   Variables: $HERE (this folder), $CFG (~/.config), $XF (XFCE settings), $BIN, $SCALE
# =============================================================================
set -uo pipefail
HERE="${WSLD_RICE_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
. "${WSLD_ROOT:-$HOME/.local/share/wsl-desktop}/linux/lib.sh"

rice_begin template

# --- 1. Packages (themes, icons, tools) --------------------------------------------
# apt_install arc-theme

# --- 2. Theme, icons, fonts ----------------------------------------------------------
# Installed themes: ls /usr/share/themes ~/.themes   |   Icons: ls /usr/share/icons
# write_xsettings "Arc-Dark" "Papirus-Dark" "Inter 10" "JetBrains Mono 10"
# write_xfwm      "Arc-Dark" "Inter Bold 9" "web code chat music" "CHM|"

# --- 3. Wallpaper -----------------------------------------------------------------------
# Put one or more images in this folder, then uncomment:
# mkdir -p "$CFG/wallpapers/my-rice"; cp "$HERE"/*.jpg "$CFG/wallpapers/my-rice/"; managed "$CFG/wallpapers/my-rice"
# set_wallpaper "$CFG/wallpapers/my-rice/wallpaper.jpg"   # a single image
# set_wallpaper "$CFG/wallpapers/my-rice" 30              # or a folder, rotating every 30 min

# --- 4. Effects and dock -------------------------------------------------------------------
# The default look already provides picom (rounded corners, shadows) and the Plank dock.
# To change the effects, copy your own picom.conf into this folder, then:
# cp "$HERE/picom.conf" "$CFG/picom/picom.conf"

# --- 5. Fine styling (menus, colors): GTK CSS ------------------------------------------------
# cp "$HERE/gtk.css" "$CFG/gtk-3.0/gtk.css"; managed "$CFG/gtk-3.0/gtk.css"

# --- 6. Terminal: prompt, aliases --------------------------------------------------------------
# shell_rc <<'EOF'
# alias ll='ls -la'
# PS1='\[\e[35m\]\u@\h \[\e[36m\]\w\[\e[0m\] $ '
# EOF

rice_end

#!/usr/bin/env bash
# shellcheck shell=bash
# =============================================================================
#  Optional extra steps, run by "rice apply" AFTER the settings of rice.toml.
#  Delete this file if rice.toml is enough.
#
#  Available (linux/lib.sh): apt_install, write_xsettings, write_xfwm, set_wallpaper,
#  autostart, on_first_session, shell_rc, set_session, managed, say, warn
#  Variables: $HERE (this folder), $RICE_DATA (copy of assets/ + downloads),
#             $CFG (~/.config), $XF (XFCE settings), $BIN (~/.local/bin), $SCALE
#  Do NOT call rice_begin / rice_end: the rice command does it.
# =============================================================================

# Terminal prompt and aliases (example)
# shell_rc <<'RC'
# alias ll='ls -la'
# PS1='\[\e[35m\]\u@\h \[\e[36m\]\w\[\e[0m\] $ '
# RC

# Effects: your own picom.conf next to this file
# cp "$HERE/picom.conf" "$CFG/picom/picom.conf"

# Fine styling of menus and panels (GTK CSS)
# cp "$HERE/gtk.css" "$CFG/gtk-3.0/gtk.css"; managed "$CFG/gtk-3.0/gtk.css"

# Another window manager instead of XFCE's (e.g. i3, bspwm): install it in rice.toml, then
# set_session i3

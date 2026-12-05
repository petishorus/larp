#!/usr/bin/env bash
# shellcheck shell=bash
# =============================================================================
#  Extra steps, run by "rice apply" AFTER the settings of rice.toml.
#  Available (linux/lib.sh): apt_install, write_xsettings, write_xfwm, set_wallpaper,
#  autostart, on_first_session, shell_rc, set_session, managed, say, warn
#  Variables: $HERE (this folder), $CFG (~/.config), $XF (XFCE settings), $BIN, $SCALE
#  Do NOT call rice_begin / rice_end: the rice command does it.
# =============================================================================

# The eww widgets replace the XFCE panel and the Plank dock of the default look.
# Panel kept (it provides the app menu, Alt+Space) but always hidden:
sed -i 's|<property name="size" type="uint" value="26"/>|&\n      <property name="autohide-behavior" type="uint" value="2"/>|' "$XF/xfce4-panel.xml"
rm -f "$CFG/autostart/wsld-plank.desktop"

# Windows: never under the top bar nor over the dock (margins in screen pixels: x $SCALE), centered
sed -i "s|<property name=\"general\" type=\"empty\">|&\n    <property name=\"margin_top\" type=\"int\" value=\"$((48 * SCALE))\"/>\n    <property name=\"margin_bottom\" type=\"int\" value=\"$((76 * SCALE))\"/>\n    <property name=\"placement_mode\" type=\"string\" value=\"center\"/>|" "$XF/xfwm4.xml"

# Terminal prompt and aliases (example)
# shell_rc <<'RC'
# PS1='\[\e[38;2;111;168;245m\]✦\[\e[0m\] \u \w\n❯ '
# RC

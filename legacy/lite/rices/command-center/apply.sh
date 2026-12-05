#!/usr/bin/env bash
# shellcheck shell=bash
# command-center: the eww bar and dashboard replace the XFCE panel and the dock.
# Runs after rice.toml (which installs eww and opens its windows).

# XFCE panel kept (it provides the app menu, Alt+Space) but always hidden
sed -i 's|<property name="size" type="uint" value="26"/>|&\n      <property name="autohide-behavior" type="uint" value="2"/>|' "$XF/xfce4-panel.xml"

# No dock: the dashboard has the launch cards
rm -f "$CFG/autostart/wsld-plank.desktop"

# Red prompt
shell_rc <<'RC'
PS1='\[\e[38;2;255;122;69m\]▌\[\e[0m\] \[\e[1;38;2;243;231;229m\]\u\[\e[0m\]\[\e[38;2;184;154;150m\] // \w\[\e[0m\]\n\[\e[38;2;255;75;62m\]›\[\e[0m\] '
RC

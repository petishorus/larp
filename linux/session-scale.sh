#!/usr/bin/env bash
# WSL Desktop — adapts the desktop scale to the transport, just before the session starts.
#   Remote Desktop: the desktop draws at the Windows scale (e.g. x2).
#   WSLg: WSLg already scales the window by the Windows scale, so the desktop draws at x1,
#   unless WSLg scaling was turned off in .wslgconfig (then it draws at the Windows scale: sharp).
STATE="$HOME/.config/wsl-desktop"
XF="$HOME/.config/xfce4/xfconf/xfce-perchannel-xml"
SCALE=1; [ -f "$STATE/display.conf" ] && . "$STATE/display.conf"
EFF=$SCALE; [ "${WSLD_TRANSPORT:-}" = "wslg" ] && [ "${WSLD_WSLG_NATIVE:-0}" != 1 ] && EFF=1

if [ -f "$XF/xsettings.xml" ]; then
  sed -i -E "s|(name=\"WindowScalingFactor\" type=\"int\" value=\")[0-9]+|\1$EFF|; s|(name=\"CursorThemeSize\" type=\"int\" value=\")[0-9]+|\1$((24 * EFF))|" "$XF/xsettings.xml"
fi
if [ -f "$XF/xfwm4.xml" ]; then
  t=$(sed -nE 's|.*name="theme" type="string" value="([^"]+)".*|\1|p' "$XF/xfwm4.xml" | head -1)
  base=${t%-xhdpi}; [ "$base" = "Default" ] || [ "$base" = "Default-xhdpi" ] && base=Default
  new=$base
  if [ "$EFF" -ge 2 ]; then
    for d in "$HOME/.themes" /usr/share/themes; do [ -d "$d/$base-xhdpi/xfwm4" ] && { new="$base-xhdpi"; break; }; done
  fi
  [ -n "$t" ] && sed -i "s|name=\"theme\" type=\"string\" value=\"$t\"|name=\"theme\" type=\"string\" value=\"$new\"|" "$XF/xfwm4.xml"
fi
exit 0

#!/usr/bin/env bash
# LARP Full: can the base tell when the left mouse button is held (a window being dragged by its
# title bar)? In the VM over SSH, Hyprland running:
#   bash /mnt/hgfs/larp/tools/full-proto/verify-drag.sh
# For 12 s it notes, 10 times a second, what hl.is_key_down(272) says (272 = left button) and where
# the active window is. Writes .probe/drag.txt.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; OUT="$HERE/.probe"; mkdir -p "$OUT"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
for d in $(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null); do
  HYPRLAND_INSTANCE_SIGNATURE=$d hyprctl version >/dev/null 2>&1 && { export HYPRLAND_INSTANCE_SIGNATURE=$d; break; }
done
hyprctl version >/dev/null 2>&1 || { echo "Hyprland not reachable"; exit 1; }
rm -f /tmp/larp-drag.log
echo "In LARP, during the next 12 seconds: drag a window by its title bar, hold it still a moment"
echo "with the button down, release it, drag it again."
read -r -p "Press Enter to start… " _
r=$(hyprctl eval '
local last = ""
_G.larp_drag_probe = hl.timer(function ()
  local ok, down = pcall(hl.is_key_down, 272)
  local w = hl.get_active_window()
  local at = w and w.at and ((w.at.x or w.at[1]) .. "," .. (w.at.y or w.at[2])) or "-"
  local line = "down=" .. tostring(ok and down or ("error " .. tostring(down))) .. " at=" .. at
  if line ~= last then
    local f = io.open("/tmp/larp-drag.log", "a"); f:write(os.date("%S "), line, "\n"); f:close()
    last = line
  end
end, { timeout = 100, type = "repeat" })' 2>&1)
echo "probe: $r"
for i in $(seq 12 -1 1); do printf '\r  %2d s ' "$i"; sleep 1; done; echo
hyprctl eval 'if _G.larp_drag_probe then _G.larp_drag_probe:set_enabled(false) end' >/dev/null 2>&1
{ echo "== hl.is_key_down(272) and the active window, when they change"; cat /tmp/larp-drag.log 2>/dev/null || echo "nothing"; } | tee "$OUT/drag.txt"

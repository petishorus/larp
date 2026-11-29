#!/usr/bin/env bash
# LARP Full: checks for the default rice, in the VM over SSH, Hyprland running:
#   bash /mnt/hgfs/larp/tools/full-proto/verify-base.sh
# 1. hidden windows: are they really out of sight?  2. can the base see the end of a window drag
# (left button released) without stealing clicks? — needed to drop a window on a screen edge.
# Writes .probe/base.txt. Ends with a config reload (removes the test binds).
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; OUT="$HERE/.probe"; mkdir -p "$OUT"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
for d in $(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null); do
  HYPRLAND_INSTANCE_SIGNATURE=$d hyprctl version >/dev/null 2>&1 && { export HYPRLAND_INSTANCE_SIGNATURE=$d; break; }
done
hyprctl version >/dev/null 2>&1 || { echo "Hyprland not reachable"; exit 1; }
exec > >(tee "$OUT/base.txt") 2>&1
trap "sleep 0.2" EXIT   # let tee finish before the prompt comes back

echo "== Windows (workspace, hidden?)"
hyprctl clients -j | jq -r '.[] | "  \(.class)  ws=\(.workspace.name)  tags=\(.tags|join(","))  at=\(.at)  size=\(.size)  mapped=\(.mapped) hidden=\(.hidden)"'
echo "== Special workspace shown on the screen?"
hyprctl monitors -j | jq -r '.[] | "  \(.name): special=\(.specialWorkspace.name // "-")"'

echo "== Test: the end of a window drag"
rm -f /tmp/larp-release.log
r=$(hyprctl eval '
local function log(what)
  local w, c = hl.get_active_window(), hl.get_cursor_pos()
  local f = io.open("/tmp/larp-release.log", "a")
  f:write(what, " cursor=", tostring(c and (c.x or c[1])), ",", tostring(c and (c.y or c[2])),
          " window=", tostring(w and w.address), " at=", tostring(w and w.at and (w.at.x or w.at[1])), ",",
          tostring(w and w.at and (w.at.y or w.at[2])), "\n")
  f:close()
end
hl.bind("mouse:272", function () log("press") end, { non_consuming = true })
hl.bind("mouse:272", function () log("release") end, { release = true, non_consuming = true })' 2>&1)
echo "  test binds: $r"
echo
echo "  In LARP now:"
echo "   1. click in a terminal and type a few letters (does it still work?)"
echo "   2. drag a window by its title bar to the LEFT edge of the screen and release"
echo "   3. click a button of a title bar (hide, maximize)"
read -r -p "  then press Enter here… " _
echo "== What the base saw"
if [ -s /tmp/larp-release.log ]; then sed 's/^/  /' /tmp/larp-release.log; else echo "  nothing"; fi
hyprctl reload >/dev/null && echo "== Test binds removed (config reloaded)"
echo "== Done: tell me if clicks, typing, dragging and the buttons still worked during the test"

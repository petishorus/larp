#!/usr/bin/env bash
# LARP Full: what Hyprland sees when you click the minimize / maximize buttons of a window.
#   bash /mnt/hgfs/larp/tools/full-proto/verify-buttons.sh
# For 40 seconds every window event is written to tools/full-proto/.probe/events.log: meanwhile,
# click the minimize button, then the maximize button (twice) of a terminal and of Thunar, and drag
# a window against the left edge of the screen. Also saves the environment of the running apps.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$HERE/.probe"; mkdir -p "$OUT"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
sig=$(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null | head -n 1); export HYPRLAND_INSTANCE_SIGNATURE="$sig"
LOG="/tmp/larp-events.log"; : > "$LOG"

lua='
local function line(name, ...)
  local f = io.open("'"$LOG"'", "a"); if not f then return end
  local parts = { os.date("%H:%M:%S"), name }
  for _, v in ipairs({ ... }) do
    if type(v) == "table" then
      local ok, cls = pcall(function() return v.class end)
      local ok2, fl = pcall(function() return v.floating end)
      local ok3, fs = pcall(function() return v.fullscreen end)
      local ok4, at = pcall(function() return v.at end)
      local ok5, sz = pcall(function() return v.size end)
      local s = ""
      if ok and cls then s = s .. "class=" .. tostring(cls) end
      if ok2 then s = s .. " floating=" .. tostring(fl) end
      if ok3 then s = s .. " fullscreen=" .. tostring(fs) end
      if ok4 and type(at) == "table" then s = s .. " at=" .. tostring(at.x or at[1]) .. "," .. tostring(at.y or at[2]) end
      if ok5 and type(sz) == "table" then s = s .. " size=" .. tostring(sz.x or sz[1]) .. "," .. tostring(sz.y or sz[2]) end
      if s == "" then for k, x in pairs(v) do s = s .. tostring(k) .. "=" .. tostring(x) .. " " end end
      table.insert(parts, "{" .. s .. "}")
    else
      table.insert(parts, tostring(v))
    end
  end
  f:write(table.concat(parts, " ") .. "\n"); f:close()
end
for _, e in ipairs({ "window.minimize", "window.fullscreen", "window.update_state", "window.open",
                     "window.close", "window.update_rules", "window.active" }) do
  hl.on(e, function(...) line(e, ...) end)
end'
r=$(hyprctl eval "$lua" 2>&1)
echo "handlers: $r"
echo "Now, within 40 seconds: minimize, then maximize twice, a terminal and Thunar; drag a window to the left edge."
for i in $(seq 40 -5 5); do echo "  $i s"; sleep 5; done
cp "$LOG" "$OUT/events.log"
hyprctl reload >/dev/null 2>&1          # drops the probe handlers
for p in $(pgrep -u "$(id -u)" -x thunar) $(pgrep -u "$(id -u)" -f ghostty | head -n 1) $(pgrep -u "$(id -u)" -x waybar); do
  echo "== $p $(cat /proc/$p/comm)"; tr '\0' '\n' < /proc/$p/environ | grep -E '^(GTK_CSD|WAYLAND_DISPLAY|XDG_CURRENT_DESKTOP|DBUS_SESSION|QT_QPA)'
done > "$OUT/env.txt" 2>&1
busctl --user list 2>/dev/null | grep -iE 'thunar|FileManager' >> "$OUT/env.txt"
hyprctl getoption misc:float_force_onscreen > "$OUT/options.txt" 2>&1
hyprctl getoption general:snap:enabled >> "$OUT/options.txt" 2>&1
tail -n 60 ~/hyprland.log > "$OUT/hyprland-tail.log" 2>/dev/null
echo "Saved in tools/full-proto/.probe (events.log, env.txt, options.txt). $(wc -l < "$OUT/events.log") events."

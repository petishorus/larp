#!/usr/bin/env bash
# LARP Full: build the official hyprbars plugin (title bars with buttons) straight from its source,
# against the Hyprland of Arch (no hyprpm), and load it — in the VM over SSH, Hyprland running:
#   bash /mnt/hgfs/larp/tools/full-proto/verify-hyprbars.sh
# The plugin stays loaded until Hyprland restarts (Super+M). Copies its documentation to .probe/.
set -u
ok()   { printf '  [ok]   %s\n' "$*"; }
bad()  { printf '  [NO]   %s\n' "$*"; }
info() { printf '  [..]   %s\n' "$*"; }
HERE="$(cd "$(dirname "$0")" && pwd)"; OUT="$HERE/.probe"; mkdir -p "$OUT"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
for d in $(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null); do   # the instance that answers (old folders stay)
  HYPRLAND_INSTANCE_SIGNATURE=$d hyprctl version >/dev/null 2>&1 && { export HYPRLAND_INSTANCE_SIGNATURE=$d; break; }
done
hyprctl version >/dev/null 2>&1 || { bad "Hyprland not reachable"; exit 1; }
ver=$(hyprctl version | sed -n 's/.*Tag: \(v[0-9.]*\).*/\1/p' | head -n 1)
info "Hyprland $ver"

echo "== Headers of the installed Hyprland"
pkg-config --modversion hyprland >/dev/null 2>&1 && ok "pkg-config hyprland $(pkg-config --modversion hyprland)" || bad "no pkg-config hyprland"
[ -d /usr/include/hyprland ] && ok "/usr/include/hyprland present" || bad "/usr/include/hyprland missing"
sudo pacman -S --needed --noconfirm git make gcc pkgconf cmake >/dev/null 2>&1 && ok "build tools" || bad "build tools"

echo "== Build"
src=/tmp/larp-hyprland-plugins; rm -rf "$src"
tag=""
for t in "$ver" "${ver%.*}.0" main; do
  if git clone -q --depth 1 -b "$t" https://github.com/hyprwm/hyprland-plugins "$src" 2>/dev/null; then tag=$t; break; fi
done
[ -n "$tag" ] && ok "hyprland-plugins source: $tag" || { bad "could not get the source"; exit 1; }
cp "$src/hyprbars/README.md" "$OUT/hyprbars-README.md" 2>/dev/null
ls "$src" > "$OUT/plugins-in-repo.txt"
cd "$src/hyprbars" || exit 1
t0=$(date +%s)
if [ -f Makefile ] && make all >"$OUT/hyprbars-build.log" 2>&1; then :
elif [ -f CMakeLists.txt ] && cmake -B build -DCMAKE_BUILD_TYPE=Release >"$OUT/hyprbars-build.log" 2>&1 && cmake --build build -j"$(nproc)" >>"$OUT/hyprbars-build.log" 2>&1; then :
fi
so=$(find "$src/hyprbars" -name '*.so' | head -n 1)
if [ -n "$so" ]; then ok "built in $(( $(date +%s) - t0 )) s: $so"; else bad "build failed (see .probe/hyprbars-build.log)"; tail -n 12 "$OUT/hyprbars-build.log"; exit 1; fi
mkdir -p ~/.local/lib/larp && cp "$so" ~/.local/lib/larp/hyprbars.so

echo "== Load"
r=$(hyprctl eval "hl.plugin.load(\"$HOME/.local/lib/larp/hyprbars.so\")" 2>&1); info "hl.plugin.load: $r"
sleep 1
hyprctl plugin list 2>&1 | tee "$OUT/plugins.txt" | grep -qi hyprbars && ok "hyprbars loaded: look at the windows" || bad "not loaded"
for k in 'plugin = { hyprbars = { bar_height = 30 } }' 'plugin = { hyprbars = { ["bar_height"] = 30 } }'; do
  r=$(hyprctl eval "hl.config({ $k })" 2>&1); info "hl.config({ $k }): $r"
done
info "getoption plugin:hyprbars:bar_height = $(hyprctl getoption plugin:hyprbars:bar_height 2>&1 | head -n 1)"
r=$(hyprctl eval 'local t = {}; for k, v in pairs(hl.plugin) do t[#t+1] = k end; local f = io.open("/tmp/larp-plugin-api.txt", "w"); f:write(table.concat(t, "\n")); f:close()' 2>&1)
info "hl.plugin contents: $(tr '\n' ' ' < /tmp/larp-plugin-api.txt 2>/dev/null) ($r)"
r=$(hyprctl eval 'local t = {}; local p = hl.plugin.hyprbars; if type(p) == "table" then for k, v in pairs(p) do t[#t+1] = k .. ":" .. type(v) end end; local f = io.open("/tmp/larp-hyprbars-api.txt", "w"); f:write(type(p) .. "\n" .. table.concat(t, "\n")); f:close()' 2>&1)
info "hl.plugin.hyprbars: $(tr '\n' ' ' < /tmp/larp-hyprbars-api.txt 2>/dev/null) ($r)"
cp /tmp/larp-plugin-api.txt /tmp/larp-hyprbars-api.txt "$OUT/" 2>/dev/null
echo "== Done (bars stay until Super+M). Files in tools/full-proto/.probe"

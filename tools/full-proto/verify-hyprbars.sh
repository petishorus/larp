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

build() {   # build hyprbars from the hyprland-plugins ref $1 into ~/.local/lib/larp/hyprbars.so
  rm -rf "$src"
  git clone -q --depth 1 -b "$1" https://github.com/hyprwm/hyprland-plugins "$src" 2>/dev/null || return 1
  cp "$src/hyprbars/README.md" "$OUT/hyprbars-README.md" 2>/dev/null
  ls "$src" > "$OUT/plugins-in-repo.txt"
  ( cd "$src/hyprbars" || exit 1
    if [ -f Makefile ]; then make all >"$OUT/hyprbars-build-$1.log" 2>&1
    else cmake -B build -DCMAKE_BUILD_TYPE=Release >"$OUT/hyprbars-build-$1.log" 2>&1 && cmake --build build -j"$(nproc)" >>"$OUT/hyprbars-build-$1.log" 2>&1; fi )
  local so; so=$(find "$src/hyprbars" -name '*.so' | head -n 1)
  [ -n "$so" ] || { tail -n 12 "$OUT/hyprbars-build-$1.log"; return 1; }
  mkdir -p ~/.local/lib/larp && cp "$so" ~/.local/lib/larp/hyprbars.so
}
hlog() { cat "$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/hyprland.log" 2>/dev/null; }
load() {   # load it; prints why when it fails
  local n; n=$(hlog | wc -l)
  r=$(hyprctl plugin load "$HOME/.local/lib/larp/hyprbars.so" 2>&1); info "hyprctl plugin load: $r"
  sleep 1
  hlog | tail -n +"$((n + 1))" | grep -iE 'plugin|hyprbars|mismatch|error|symbol' | tail -n 15 | tee -a "$OUT/hyprbars-load.log" | sed 's/^/         log: /'
  hyprctl plugin list 2>&1 | tee "$OUT/plugins.txt" | grep -qi hyprbars
}

echo "== Build and load"
src=/tmp/larp-hyprland-plugins; : > "$OUT/hyprbars-load.log"
loaded=""
if [ "${1:-}" != "--rebuild" ] && [ -f ~/.local/lib/larp/hyprbars.so ]; then
  info "reusing ~/.local/lib/larp/hyprbars.so (--rebuild to build again)"
  load && loaded=built
fi
[ -n "$loaded" ] || for t in "$ver" "${ver%.*}.0" main; do
  t0=$(date +%s)
  if ! build "$t"; then info "source $t: not available or build failed"; continue; fi
  ok "built from $t in $(( $(date +%s) - t0 )) s"
  if load; then loaded=$t; break; fi
  bad "built from $t but not loaded"
done
[ -n "$loaded" ] && ok "hyprbars loaded (source $loaded): look at the windows" || { bad "hyprbars could not be loaded (see .probe/hyprbars-load.log)"; exit 1; }
btn=$(cat <<'LUA'
hl.plugin.hyprbars.add_button({ bg_color = "rgb(ff4040)", fg_color = "rgb(ffffff)", size = 14, icon = "x",
  action = [[hyprctl dispatch 'hl.dsp.window.close()']] })
LUA
)
r=$(hyprctl eval "$btn" 2>&1); info "test button (red, closes the window): $r"
echo "== Are the bars there?"
n0=$(hlog | wc -l)
r=$(hyprctl eval 'hl.config({ plugin = { hyprbars = { bar_height = 30, bar_color = "rgba(ff00ffff)", bar_part_of_window = true } } })' 2>&1)
info "bright pink bars, 30 px: $r"
info "getoption bar_height = $(hyprctl getoption plugin:hyprbars:bar_height 2>&1 | head -n 1)"
r=$(hyprctl dispatch 'hl.dsp.exec_cmd("thunar")' 2>&1); info "opening a new Thunar: $r"
sleep 3
hyprctl clients -j | jq -r '.[] | "\(.address) \(.class)"' | while read -r a c; do
  d=$(hyprctl decorations "address:$a" 2>&1 | tail -n +2 | awk '{ $NF=""; print }' | tr -s ' \n' ' ')
  info "window $c: $d"
done | tee "$OUT/hyprbars-decorations.txt"
hlog | tail -n +"$((n0 + 1))" | grep -iE 'hyprbar|decor|error|ERR|WARN|exception' | cut -c1-240 | tail -n 15 | tee -a "$OUT/hyprbars-load.log" | sed 's/^/         log: /'
echo "== Done. The plugin stays loaded until Hyprland restarts: take a screenshot now. Files in tools/full-proto/.probe"

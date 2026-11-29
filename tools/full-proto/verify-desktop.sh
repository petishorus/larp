#!/usr/bin/env bash
# LARP Full: checks for a desktop with free windows (floating, title bars with buttons, hiding),
# run in the VM over SSH with Hyprland running:
#   bash /mnt/hgfs/larp/tools/full-proto/verify-desktop.sh
# 1. window rules: a test window opens floating, centered, sized (then the rule is removed);
# 2. title bars: builds the official hyprbars plugin with hyprpm (Hyprland's own plugin manager,
#    official hyprwm repository; a few minutes the first time) and checks it loads;
# 3. themes available in Arch's official repositories;
# 4. copies Hyprland's Lua API description (/usr/share/hypr/stubs) and the plugin's documentation
#    into the shared folder (tools/full-proto/.probe/, not committed), for the LARP code.
# Prints a report to paste back. The plugin stays installed but is disabled at the end.
set -u
ok()   { printf '  [ok]   %s\n' "$*"; }
bad()  { printf '  [NO]   %s\n' "$*"; }
info() { printf '  [..]   %s\n' "$*"; }
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$HERE/.probe"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
sig=$(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null | head -n 1)
[ -n "$sig" ] && export HYPRLAND_INSTANCE_SIGNATURE="$sig"
for s in "$XDG_RUNTIME_DIR"/wayland-*; do case "$s" in *.lock) ;; *) export WAYLAND_DISPLAY="${s##*/}"; break ;; esac; done
hyprctl version >/dev/null 2>&1 || { bad "Hyprland not reachable (open LARP Full first)"; exit 1; }
rm -rf "$OUT"; mkdir -p "$OUT"

echo "== Window rules"
r=$(hyprctl eval 'hl.window_rule({ name = "larp-probe", match = { class = "^(larp-probe)$" }, float = true, center = true, size = "50% 50%" })' 2>&1)
info "hl.window_rule: ${r:-(no output)}"
kitty --class larp-probe -e sleep 20 >/dev/null 2>&1 &
kp=$!
sleep 2.5
c=$(hyprctl clients -j | python3 -c 'import json,sys
for c in json.load(sys.stdin):
    if c.get("class")=="larp-probe": print(c.get("floating"), c.get("size"), c.get("at"))')
[ -n "$c" ] && info "test window: floating size at = $c" || bad "test window not found"
case "$c" in True*) ok "window rule float works" ;; *) bad "window rule float did not apply" ;; esac
kill $kp 2>/dev/null
hyprctl eval 'hl.window_rule({ name = "larp-probe", enabled = false })' >/dev/null 2>&1
hyprctl reload >/dev/null 2>&1

echo "== Title bars (hyprbars)"
if ! command -v hyprpm >/dev/null; then
    sudo pacman -S --needed --noconfirm hyprpm >/dev/null 2>&1 && ok "hyprpm installed" || bad "hyprpm not installable"
fi
sudo pacman -S --needed --noconfirm cmake meson cpio pkgconf git gcc >/dev/null 2>&1 && ok "build tools" || bad "build tools"
t0=$(date +%s)
if hyprpm update >"$OUT/hyprpm-update.log" 2>&1; then ok "hyprpm update ($(( $(date +%s) - t0 )) s)"; else bad "hyprpm update failed (see .probe/hyprpm-update.log)"; tail -n 5 "$OUT/hyprpm-update.log"; fi
hyprpm add https://github.com/hyprwm/hyprland-plugins >"$OUT/hyprpm-add.log" 2>&1 <<< y \
    && ok "hyprland-plugins built ($(( $(date +%s) - t0 )) s)" || { bad "hyprpm add failed (see .probe/hyprpm-add.log)"; tail -n 8 "$OUT/hyprpm-add.log"; }
hyprpm list > "$OUT/hyprpm-list.txt" 2>&1 && info "plugins available: $(grep -oE '[a-z0-9-]+' "$OUT/hyprpm-list.txt" | grep -vE '^(repository|plugin|enabled|true|false|hyprland|plugins|https|github|com|hyprwm)$' | sort -u | tr '\n' ' ')"
hyprpm enable hyprbars >"$OUT/hyprpm-enable.log" 2>&1 && ok "hyprbars enabled" || bad "hyprbars not enabled"
hyprpm reload >>"$OUT/hyprpm-enable.log" 2>&1
sleep 1
hyprctl plugin list 2>&1 | tee "$OUT/plugins.txt" | grep -qi hyprbars && ok "hyprbars loaded in Hyprland" || bad "hyprbars not loaded"
r=$(hyprctl eval 'hl.config({ plugin = { hyprbars = { bar_height = 26 } } })' 2>&1)
info "plugin config in Lua: ${r:-(no output)}; getoption: $(hyprctl getoption plugin:hyprbars:bar_height 2>&1 | head -n 1)"
src=$(find / -xdev -type d -path '*hyprland-plugins*' -name hyprbars 2>/dev/null | head -n 1)
if [ -n "$src" ]; then
    mkdir -p "$OUT/hyprbars"; cp "$src"/*.md "$src"/*.cpp "$src"/*.hpp "$OUT/hyprbars/" 2>/dev/null
    ok "hyprbars source and docs copied (from $src)"
else
    info "hyprbars source not found on disk"
fi
hyprpm disable hyprbars >/dev/null 2>&1; hyprpm reload >/dev/null 2>&1
info "hyprbars disabled again (LARP will enable it with its settings)"

echo "== Themes in the official repositories"
for p in adw-gtk-theme gnome-themes-extra materia-gtk-theme arc-gtk-theme kvantum qt5ct qt6ct \
         papirus-folders bibata-cursor-theme capitaine-cursors breeze breeze-gtk; do
    v=$(LC_ALL=C pacman -Si "$p" 2>/dev/null | awk -F': ' '/^Version/{print $2; exit}')
    [ -n "$v" ] && ok "$p $v" || info "$p: not in the official repositories"
done

echo "== Hyprland tools in the official repositories"
for p in hyprpolkitagent hyprpicker hyprlock hypridle hyprsunset hyprshot grimblast hyprland-qt-support \
         hyprsysteminfo hyprland-guiutils cliphist wl-clip-persist; do
    v=$(LC_ALL=C pacman -Si "$p" 2>/dev/null | awk -F': ' '/^Version/{print $2; exit}')
    [ -n "$v" ] && ok "$p $v" || info "$p: not in the official repositories"
done

echo "== Hyprland Lua API"
if [ -d /usr/share/hypr/stubs ]; then
    cp -r /usr/share/hypr/stubs "$OUT/stubs" && ok "stubs copied ($(find "$OUT/stubs" -type f | wc -l) files)"
else
    bad "/usr/share/hypr/stubs not found"; ls /usr/share/hypr 2>&1 | head
fi
hyprctl version > "$OUT/version.txt" 2>&1
echo "== Done: the files are in tools/full-proto/.probe (Windows: the same folder of the repository)"

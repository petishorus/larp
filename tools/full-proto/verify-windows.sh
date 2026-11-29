#!/usr/bin/env bash
# LARP Full: checks for free windows without plugins (Hyprland 0.57 Lua), in the VM over SSH with
# Hyprland running:   bash /mnt/hgfs/larp/tools/full-proto/verify-windows.sh
# Opens a few test windows for some seconds (they close by themselves). Prints a report.
set -u
ok()   { printf '  [ok]   %s\n' "$*"; }
bad()  { printf '  [NO]   %s\n' "$*"; }
info() { printf '  [..]   %s\n' "$*"; }
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
sig=$(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null | head -n 1)
[ -n "$sig" ] && export HYPRLAND_INSTANCE_SIGNATURE="$sig"
for s in "$XDG_RUNTIME_DIR"/wayland-*; do case "$s" in *.lock) ;; *) export WAYLAND_DISPLAY="${s##*/}"; break ;; esac; done
hyprctl version >/dev/null 2>&1 || { bad "Hyprland not reachable (open LARP Full first)"; exit 1; }

client() { # client <class>: floating, size, position, workspace name, address, tags
  hyprctl clients -j | python3 -c 'import json,sys
for c in json.load(sys.stdin):
    if c.get("class")==sys.argv[1]:
        print(c.get("floating"), c.get("size"), c.get("at"), c["workspace"]["name"], c.get("address"), c.get("tags")); break' "$1"
}
d() { local r; r=$(hyprctl dispatch "$1" 2>&1); printf '%s' "${r:-ok}"; }

echo "== Graphics (for a GPU terminal)"
gl=$(eglinfo -B 2>/dev/null | grep -m1 -iE 'OpenGL (core )?profile version' )
info "${gl:-eglinfo gave no OpenGL version}"
info "VMware virtual hardware: $(sudo dmidecode -s system-product-name 2>/dev/null) $(cat /sys/class/drm/card0/device/uevent 2>/dev/null | grep -m1 PCI_ID)"
if command -v ghostty >/dev/null || sudo pacman -S --needed --noconfirm ghostty >/dev/null 2>&1; then
    ghostty --class=larp.probe.ghostty -e sleep 12 >/tmp/larp-ghostty.log 2>&1 &
    sleep 4
    c=$(client larp.probe.ghostty)
    if [ -n "$c" ]; then ok "ghostty opens: $c"; else bad "ghostty did not open: $(tail -n 3 /tmp/larp-ghostty.log | tr '\n' ' ')"; fi
else
    bad "ghostty not installable"
fi

echo "== Free windows"
r=$(hyprctl eval 'hl.window_rule({ name = "larp-probe-float", match = { class = "^(larp\\.probe.*)$" }, float = true })' 2>&1)
info "float rule: $r"
kitty --class larp.probe.a -e sleep 25 >/dev/null 2>&1 &
sleep 2.5
info "new window: $(client larp.probe.a)"
info "center(): $(d 'hl.dsp.window.center()')  ->  $(client larp.probe.a)"
info "resize({x=900,y=600}): $(d 'hl.dsp.window.resize({ x = 900, y = 600 })')  ->  $(client larp.probe.a)"
info "center() again: $(d 'hl.dsp.window.center()')  ->  $(client larp.probe.a)"

echo "== Hide and bring back (special workspace, tag)"
addr=$(client larp.probe.a | awk '{print $NF}' ); addr=$(client larp.probe.a | grep -oE '0x[0-9a-f]+' | head -n 1)
ws=$(hyprctl activeworkspace -j | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')
info "tag: $(d 'hl.dsp.window.tag({ tag = "+minimized" })')"
info "move to special: $(d 'hl.dsp.window.move({ workspace = "special:minimized", follow = false })')  ->  $(client larp.probe.a)"
case "$(client larp.probe.a)" in *special:minimized*) ok "hidden in special:minimized" ;; *) bad "not hidden" ;; esac
info "bring back by address: $(d "hl.dsp.window.move({ workspace = $ws, window = \"address:$addr\" })")  ->  $(client larp.probe.a)"
case "$(client larp.probe.a)" in *special:minimized*) bad "still hidden" ;; *) ok "back on workspace $ws" ;; esac
info "focus by address: $(d "hl.dsp.focus({ window = \"address:$addr\" })")"
info "move by tag: $(d 'hl.dsp.window.move({ workspace = "special:minimized", follow = false, window = "tag:minimized" })') -> $(client larp.probe.a)"
info "back by tag: $(d "hl.dsp.window.move({ workspace = $ws, window = \"tag:minimized\" })") -> $(client larp.probe.a)"
info "clear tag: $(d "hl.dsp.window.tag({ tag = \"-minimized\", window = \"address:$addr\" })") -> $(client larp.probe.a)"

echo "== Event when an app asks to minimize"
r=$(hyprctl eval 'hl.on("window.minimize", function(w, a, b) print("LARP-PROBE minimize", w and w.class, tostring(a), tostring(b)) end)' 2>&1)
info "hl.on(window.minimize): $r"
info "(click the minimize button of a GTK window later to see it in the Hyprland log)"

echo "== GTK title bars (GTK_CSD=1)"
GTK_CSD=1 mousepad >/dev/null 2>&1 &
mp=$!
sleep 3
info "mousepad with GTK_CSD=1: $(client org.xfce.mousepad)  (look at it: title bar with buttons?)"
sleep 6; kill $mp 2>/dev/null

hyprctl eval 'hl.window_rule({ name = "larp-probe-float", enabled = false })' >/dev/null 2>&1
pkill -f 'larp.probe' 2>/dev/null
hyprctl reload >/dev/null 2>&1
echo "== Done"

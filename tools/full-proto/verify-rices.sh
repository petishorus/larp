#!/usr/bin/env bash
# LARP Full: checks what decision 0013 (rices on LARP Full) relies on, in the running VM.
#   bash /mnt/hgfs/larp/tools/full-proto/verify-rices.sh        (over SSH, Hyprland running)
# Read-only, except a few seconds of a test setting: hyprland.lua is backed up, a probe module is
# required, then everything is restored and reloaded. Prints a report to paste back.
set -u
ok()   { printf '  [ok]   %s\n' "$*"; }
bad()  { printf '  [NO]   %s\n' "$*"; }
info() { printf '  [..]   %s\n' "$*"; }

export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
sig=$(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null | head -n 1)
[ -n "$sig" ] && export HYPRLAND_INSTANCE_SIGNATURE="$sig"
for s in "$XDG_RUNTIME_DIR"/wayland-*; do case "$s" in *.lock) ;; *) export WAYLAND_DISPLAY="${s##*/}"; break ;; esac; done

echo "== System"
info "$(uname -r), $(Hyprland --version 2>/dev/null | head -n 1 | cut -c1-60)"
python3 -c 'import tomllib' 2>/dev/null && ok "python3 $(python3 -c 'import sys;print(sys.version.split()[0])') with tomllib" || bad "python3 tomllib"
lua=$(ldd "$(command -v Hyprland)" 2>/dev/null | grep -oE 'lib(lua|luajit)[^ ]*' | head -n 1)
info "Hyprland links ${lua:-no shared Lua library (static?)}"
for c in luac luac5.4 luajit; do command -v "$c" >/dev/null && info "Lua checker available: $c"; done
systemctl is-active --quiet sshd && ok "sshd running" || bad "sshd not running"

echo "== Arch packages (official repositories)"
for p in waybar quickshell rofi fuzzel wofi mako swaync dunst hyprpaper swaybg awww hyprlock hypridle \
         grim slurp jq inotify-tools kitty foot alacritty ghostty nwg-look papirus-icon-theme \
         gtk-layer-shell rust cargo lua luajit eww; do
    v=$(LC_ALL=C pacman -Si "$p" 2>/dev/null | awk -F': ' '/^Repository/{r=$2} /^Version/{v=$2} END{if(v) print r"/"v}')
    if [ -n "$v" ]; then ok "$p  $v"; else bad "$p  (not in the official repositories)"; fi
done

echo "== Hyprland config modules"
if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] || ! hyprctl version >/dev/null 2>&1; then
    bad "Hyprland not reachable (is it running in the VM?)"; exit 0
fi
conf="$HOME/.config/hypr/hyprland.lua"
backup="$conf.verify-backup"
probe="$HOME/.config/hypr/larp-probe.lua"
elsewhere="$HOME/.cache/larp-probe-elsewhere.lua"
gaps() { hyprctl getoption general:gaps_in 2>/dev/null | grep -oE '[0-9]+' | head -n 1; }
restore() {
    [ -f "$backup" ] && mv -f "$backup" "$conf"
    rm -f "$probe" "$elsewhere"
    hyprctl reload >/dev/null 2>&1
}
trap restore EXIT
before=$(gaps); info "gaps_in now: $before"
cp "$conf" "$backup"

printf 'hl.config({ general = { gaps_in = 3 } })\n' > "$probe"
printf '\nrequire("larp-probe")\n' >> "$conf"
sleep 2
[ "$(gaps)" = 3 ] && ok "require(\"larp-probe\") loaded, config reloaded by itself on save" \
    || { hyprctl reload >/dev/null; sleep 1; [ "$(gaps)" = 3 ] && ok "require works (after hyprctl reload, no auto reload)" || bad "require(\"larp-probe\") not applied (gaps_in $(gaps))"; }

printf 'hl.config({ general = { gaps_in = 4 } })\n' > "$probe"
sleep 2
[ "$(gaps)" = 4 ] && ok "editing the required file reloads by itself" || info "editing the required file does not reload by itself (rice dev will run hyprctl reload)"
hyprctl reload >/dev/null; sleep 1
[ "$(gaps)" = 4 ] && ok "hyprctl reload picks up the edited module" || bad "hyprctl reload keeps the old module (gaps_in $(gaps))"

printf 'hl.config({ general = { gaps_in = 5 } })\n' > "$elsewhere"
cp "$backup" "$conf"; printf '\nrequire("%s")\n' "$elsewhere" >> "$conf"
hyprctl reload >/dev/null; sleep 1
[ "$(gaps)" = 5 ] && ok "require of an absolute path outside ~/.config/hypr works" || bad "absolute require failed (gaps_in $(gaps))"

printf 'hl.config({ general = { gaps_in = 7 } })\nthis is not lua\n' > "$elsewhere"
hyprctl reload >/dev/null; sleep 1
errs=$(hyprctl configerrors 2>/dev/null | head -n 3 | tr '\n' ' ')
hyprctl version >/dev/null 2>&1 && ok "Hyprland survives a broken module (gaps_in $(gaps); errors: ${errs:-none reported})" || bad "Hyprland stopped answering after a broken module"

printf 'hl.config({ general = { gaps_in = 8 } })\n' > "$elsewhere"
cp "$backup" "$conf"; printf '\nlocal ok, err = pcall(require, "%s")\nif not ok then print(err) end\n' "$elsewhere" >> "$conf"
hyprctl reload >/dev/null; sleep 1
[ "$(gaps)" = 8 ] && ok "pcall(require, …) works (a rice error can be contained)" || info "pcall(require, …) did not apply (gaps_in $(gaps))"

restore; trap - EXIT; sleep 1
[ "$(gaps)" = "$before" ] && ok "config restored (gaps_in $before)" || bad "gaps_in is $(gaps), expected $before: check ~/.config/hypr/hyprland.lua"

echo "== Screenshot"
if command -v grim >/dev/null; then
    grim /tmp/larp-probe.png 2>/dev/null && ok "grim: $(python3 -c 'import struct;d=open("/tmp/larp-probe.png","rb").read(24);print("%dx%d"%struct.unpack(">II",d[16:24]))')" || bad "grim failed"
    rm -f /tmp/larp-probe.png
else
    info "grim not installed"
fi
echo "== Done"

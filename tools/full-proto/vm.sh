#!/usr/bin/env bash
# LARP Full: the development loop of an AI assistant (or you) on the VM, from Windows over SSH:
#   ssh -F "$env:LOCALAPPDATA\LARP\ssh_config" larp-full bash /mnt/hgfs/larp/tools/full-proto/vm.sh <command>
# The repository is shared with the VM at /mnt/hgfs/larp, so files written to .probe/ show up in the
# Windows clone at once (tools/full-proto/.probe/, ignored by git).
#
#   update            apply the repository to the VM (setup-arch.sh: tools, base, plugins, rice)
#   reload            hyprctl reload (the base config) — windows stay
#   restart           restart Hyprland (like Super+M): needed for larp-edges, larp-plugins, waybar
#   shot [name]       screenshot of the desktop → .probe/<name>.png (default: screen)
#   run <command…>    a command in the desktop's environment (hyprctl, notify-send, apps…)
#   open <app…>       start an app on the desktop (ghostty, thunar, firefox…), detached
#   state             windows, desktops, monitors, plugins, LARP daemons
#   logs              the end of Hyprland's log, edges.log, rice log
set -u
REPO=/mnt/hgfs/larp
PROBE="$REPO/tools/full-proto/.probe"
mkdir -p "$PROBE"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

desktop_env() { # the environment of the running Hyprland (the newest instance that answers)
  local sig w
  for sig in $(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null); do
    HYPRLAND_INSTANCE_SIGNATURE=$sig hyprctl version >/dev/null 2>&1 || continue
    export HYPRLAND_INSTANCE_SIGNATURE=$sig
    w=$(ls "$XDG_RUNTIME_DIR" 2>/dev/null | grep -m1 -E '^wayland-[0-9]+$')
    export WAYLAND_DISPLAY="${w:-wayland-1}"
    return 0
  done
  echo "Hyprland is not running (is the LARP Full window open?)" >&2
  return 1
}

case "${1:-}" in
  update) bash "$REPO/tools/full-proto/setup-arch.sh" ;;
  reload) desktop_env && hyprctl reload ;;
  restart)
    desktop_env || exit 1
    hyprctl dispatch 'hl.dsp.exit()' >/dev/null
    for _ in $(seq 30); do sleep 1; desktop_env 2>/dev/null && break; done
    desktop_env && echo "Hyprland restarted" ;;
  shot)
    desktop_env || exit 1
    out="$PROBE/${2:-screen}.png"
    grim "$out" && echo "$out (Windows: tools\\full-proto\\.probe\\${2:-screen}.png)" ;;
  run) shift; desktop_env && "$@" ;;
  open) shift; desktop_env && setsid "$@" >/dev/null 2>&1 < /dev/null & sleep 1 ;;
  state)
    desktop_env || exit 1
    echo "== windows"; hyprctl clients -j | jq -r '.[] | "  \(.class)  \"\(.title)\"  ws=\(.workspace.name)  at=\(.at)  size=\(.size)  floating=\(.floating)"'
    echo "== desktops"; hyprctl workspaces -j | jq -r '.[] | "  \(.name): \(.windows) window(s)"'
    echo "== monitors"; hyprctl monitors -j | jq -r '.[] | "  \(.name) \(.width)x\(.height) scale=\(.scale) reserved=\(.reserved) special=\(.specialWorkspace.name)"'
    echo "== plugins"; hyprctl plugin list | sed 's/^/  /'
    echo "== LARP daemons"; pgrep -af 'larp-|waybar|mako|swaybg' | sed 's/^/  /' ;;
  logs)
    desktop_env 2>/dev/null
    echo "== Hyprland (errors, last 30)"
    grep -iE 'err|warn|lua' "$XDG_RUNTIME_DIR/hypr/${HYPRLAND_INSTANCE_SIGNATURE:-x}/hyprland.log" 2>/dev/null | tail -n 30 | cut -c1-240
    echo "== edges.log (last 20)"; tail -n 20 ~/.cache/wsl-desktop/full/edges.log 2>/dev/null
    echo "== rice log (last 30)"; bash ~/.local/share/wsl-desktop/linux/rice log 2>/dev/null | tail -n 30 ;;
  *) sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac

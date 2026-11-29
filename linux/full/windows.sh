#!/usr/bin/env bash
# =============================================================================
#  LARP Full — larp-windows: hidden windows and the window mode (protected base, every rice)
#    larp-windows restore          choose a hidden window and bring it back (Super+Shift+H)
#    larp-windows restore-all      bring every hidden window back
#    larp-windows bar              one line of JSON for a waybar custom module (hidden windows)
#    larp-windows mode free|tiled|toggle   free (floating) or tiled windows (Super+T)
#  Hidden windows live in the special workspace "hidden" with the tag "hidden" (hyprland.lua).
# =============================================================================
set -u
FULL="$HOME/.config/wsl-desktop/full"

hidden() { # address<TAB>class<TAB>title of each hidden window
  hyprctl clients -j 2>/dev/null | python3 -c 'import json, sys
for c in json.load(sys.stdin):
    if c.get("workspace", {}).get("name") == "special:hidden":
        print(c["address"], c.get("class", ""), (c.get("title") or "").replace("\t", " "), sep="\t")'
}

bring_back() { # bring_back <address>
  local ws
  ws=$(hyprctl activeworkspace -j | python3 -c 'import json, sys; print(json.load(sys.stdin)["id"])')
  hyprctl dispatch "hl.dsp.window.move({ workspace = $ws, window = \"address:$1\" })" >/dev/null
  hyprctl dispatch "hl.dsp.window.tag({ tag = \"-hidden\", window = \"address:$1\" })" >/dev/null
  hyprctl dispatch "hl.dsp.focus({ window = \"address:$1\" })" >/dev/null
}

case "${1:-}" in
  restore)
    mapfile -t rows < <(hidden)
    [ ${#rows[@]} -gt 0 ] || { notify-send -a LARP "No hidden window" 2>/dev/null; exit 0; }
    if [ ${#rows[@]} -eq 1 ]; then bring_back "${rows[0]%%$'\t'*}"; exit 0; fi
    choice=$(for r in "${rows[@]}"; do IFS=$'\t' read -r a c t <<< "$r"; printf '%s   —   %s   [%s]\n' "$t" "$c" "$a"; done |
             wofi --dmenu --insensitive --prompt "Hidden windows" --width 640 2>/dev/null)
    a=$(printf '%s' "$choice" | grep -oE '0x[0-9a-f]+\]$' | tr -d ']')
    [ -n "$a" ] && bring_back "$a" ;;
  restore-all)
    while IFS=$'\t' read -r a _; do [ -n "$a" ] && bring_back "$a"; done < <(hidden) ;;
  bar)
    n=$(hidden | grep -c . )
    if [ "$n" -gt 0 ]; then
      tip=$(hidden | cut -f3 | head -n 10 | sed 's/"/\\"/g' | paste -sd '|' - | sed 's/|/\\n/g')
      printf '{"text": "\\uf2d0 %s", "tooltip": "Hidden windows (click to bring one back):\\n%s", "class": "hidden"}\n' "$n" "$tip"
    else
      printf '{"text": "", "tooltip": "", "class": "none"}\n'
    fi ;;
  mode)
    cur=$(cat "$FULL/windows" 2>/dev/null || echo free)
    case "${2:-toggle}" in
      free) new=free ;; tiled) new=tiled ;;
      toggle) [ "$cur" = tiled ] && new=free || new=tiled ;;
      *) echo "Usage: larp-windows mode free|tiled|toggle"; exit 1 ;;
    esac
    mkdir -p "$FULL"; echo "$new" > "$FULL/windows"
    hyprctl reload >/dev/null
    notify-send -a LARP "Windows: $new" "$([ "$new" = free ] && echo 'New windows open floating and centered.' || echo 'New windows are tiled side by side.')" 2>/dev/null ;;
  *) sed -n '3,9p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac

#!/usr/bin/env bash
# =============================================================================
#  rice — the commands that differ on LARP Full (Arch + Hyprland in the VMware VM)
#  Called by extensions/ricing/rice when ~/.config/wsl-desktop/engine says "full":
#    rice list | apply <id> [--from <folder>] | reset | dev <id> [--from <folder>] | shot <id>
#    rice new <id> [--like <rice>] | info base | connect | kit
#  The rest (check, info, install, update, remove, ask, take, get, sha, edit, export, log) is the
#  same as on LARP Lite. Unlike LARP Lite, apply does not restart the desktop: Hyprland, the bar and
#  the wallpaper reload in place, and the commands also work from an SSH terminal.
# =============================================================================
set -uo pipefail
export WSLD_ROOT="${WSLD_ROOT:-$HOME/.local/share/wsl-desktop}"
# shellcheck disable=SC1091
. "$WSLD_ROOT/extensions/ricing/lib.sh"
USER_RICES="$HOME/.config/wsl-desktop/rices"
LOG="$HOME/.cache/wsl-desktop/rice.log"
BASE="$WSLD_ROOT/box/desktop/base"

engine_of_dir() { python3 -c 'import sys,tomllib; print(tomllib.load(open(sys.argv[1]+"/rice.toml","rb")).get("engine","lite"))' "$1" 2>/dev/null; }

find_rice() {
  [ "$1" = base ] && { echo "$BASE"; return 0; }
  case "$1" in */*|.) [ -d "$1" ] && { (cd "$1" && pwd); return 0; } ;; esac
  local d
  for d in "$USER_RICES/$1" "$WSLD_ROOT/rices/$1"; do
    [ -f "$d/rice.toml" ] && { echo "$d"; return 0; }
  done
  return 1
}

# A Windows folder (C:\…) as seen from the VM: the VMware shared folder "rices" is
# %USERPROFILE%\LARP\rices; any shared folder is under /mnt/hgfs.
guest_path() {
  local p="$1" rest
  case "$p" in
    [A-Za-z]:\\*|[A-Za-z]:/*)
      p=${p//\\//}
      rest=$(printf '%s' "$p" | sed -n 's|^.*/[Ll][Aa][Rr][Pp]/[Rr][Ii][Cc][Ee][Ss]/*||p')
      if [ -n "$rest" ] || printf '%s' "$p" | grep -qi '/larp/rices/*$'; then
        echo "/mnt/hgfs/rices/$rest"; return 0
      fi
      echo "The VM sees only shared folders: put the rice in %USERPROFILE%\\LARP\\rices\\<name> (shared as /mnt/hgfs/rices), or give its /mnt/hgfs/… path." >&2
      return 1 ;;
  esac
  echo "$p"
}

copy_from() { # copy_from <name> <folder>: the rice is edited there, copied into your rices
  local from
  from=$(guest_path "$2") || return 1
  [ -f "$from/rice.toml" ] || { echo "No rice.toml in $from" >&2; return 1; }
  [[ "$1" =~ ^[a-z0-9][a-z0-9-]{1,30}$ ]] || { echo "Name: lowercase letters, digits and '-'" >&2; return 1; }
  mkdir -p "$USER_RICES/$1"; cp -ru "$from/." "$USER_RICES/$1/"
  echo "$from" > "$USER_RICES/$1/.from"
  echo "$from"
}

need_desktop() {
  in_desktop || { echo "'rice $1' needs the LARP Full desktop running (open LARP Full on Windows)."; exit 1; }
}

case "${1:-}" in
  list|ls)
    cur=$(cat "$STATE/current" 2>/dev/null || echo base)
    printf '%s %-16s %s\n' "$([ "$cur" = base ] && echo '*' || echo ' ')" base "Jade & Tide, the default look of LARP Full"
    seen=" base "
    for d in "$USER_RICES"/*/ "$WSLD_ROOT"/rices/*/; do
      n=$(basename "$d"); case "$seen" in *" $n "*) continue ;; esac
      [ "${n#_}" = "$n" ] && [ -f "$d/rice.toml" ] || continue
      [ "$(engine_of_dir "$d")" = full ] || continue
      seen="$seen$n "
      desc=$(python3 "$KIT" info "$d" 2>/dev/null | sed -n 2p | sed 's/^ *//')
      printf '%s %-16s %s%s\n' "$([ "$cur" = "$n" ] && echo '*' || echo ' ')" "$n" "$desc" \
        "$(case "$d" in "$USER_RICES"*) echo '  [yours]' ;; esac)"
    done ;;
  info)
    [ "${2:-}" = base ] || exec bash "$WSLD_ROOT/extensions/ricing/rice" "$@"
    python3 "$KIT" info "$BASE" ;;
  apply)
    [ -n "${2:-}" ] || { echo "Usage: rice apply <name>  (see: rice list)"; exit 1; }
    if [ "${3:-}" = "--from" ]; then
      [ -n "${4:-}" ] || { echo "Usage: rice apply <name> --from <folder>"; exit 1; }
      copy_from "$2" "$4" >/dev/null || exit 1
    fi
    d=$(find_rice "$2") || { echo "Rice not found: $2  (see: rice list)"; exit 1; }
    mkdir -p "$(dirname "$LOG")"; echo "=== rice apply $2 — $(date) ===" > "$LOG"
    ( apply_full "$d" ) 2>&1 | tee -a "$LOG" ;;
  reset)
    mkdir -p "$(dirname "$LOG")"; echo "=== rice reset — $(date) ===" > "$LOG"
    ( apply_full "$BASE" ) 2>&1 | tee -a "$LOG" ;;
  dev)
    [ -n "${2:-}" ] || { echo "Usage: rice dev <name> [--from <folder>]"; exit 1; }
    need_desktop dev
    from=""
    if [ "${3:-}" = "--from" ]; then
      [ -n "${4:-}" ] || { echo "Usage: rice dev <name> --from <folder>"; exit 1; }
      from=$(copy_from "$2" "$4") || exit 1
    fi
    d=$(find_rice "$2") || { echo "Rice not found: $2"; exit 1; }
    [ "$d" = "$BASE" ] && { echo "base is built in: make your own copy (rice new my-rice --like base)"; exit 1; }
    WSLD_DEV_FROM="$from" exec bash "$WSLD_ROOT/extensions/ricing/dev.sh" "$d" ;;
  shot)
    [ -n "${2:-}" ] || { echo "Usage: rice shot <name>"; exit 1; }
    d=$(find_rice "$2") || { echo "Rice not found: $2"; exit 1; }
    need_desktop shot
    python3 "$KIT" shot "$d" || exit 1
    if [ -f "$d/.from" ] && [ -d "$(cat "$d/.from")" ]; then
      cp "$d/preview.jpg" "$(cat "$d/.from")/" && echo "Also copied to $(cat "$d/.from")/preview.jpg"
    fi ;;
  new)
    [ -n "${2:-}" ] || { echo "Usage: rice new <name> [--like <rice>]"; exit 1; }
    [[ "$2" =~ ^[a-z0-9][a-z0-9-]{1,30}$ ]] || { echo "Name: lowercase letters, digits and '-' (2-31 characters)"; exit 1; }
    dst="$USER_RICES/$2"; [ -e "$dst" ] && { echo "Already exists: $dst"; exit 1; }
    src="$WSLD_ROOT/rices/_template-full"
    if [ "${3:-}" = "--like" ]; then
      [ -n "${4:-}" ] || { echo "Usage: rice new <name> --like <rice>   (e.g. base)"; exit 1; }
      src=$(find_rice "$4") || { echo "Rice not found: $4  (rice list shows them)"; exit 1; }
      [ "$(engine_of_dir "$src")" = full ] || { echo "$4 is a LARP Lite rice: start from a LARP Full one (e.g. base)."; exit 1; }
    elif [ -n "${3:-}" ]; then
      echo "Usage: rice new <name> [--like <rice>]   (--widgets is the LARP Lite eww kit)"; exit 1
    fi
    author=$(git config --global user.name 2>/dev/null); author=${author:-${USER:-$(id -un)}}
    author=${author//[\/&\"]/}
    mkdir -p "$dst"
    (cd "$src" && tar --exclude=.git --exclude='preview.*' --exclude=.source --exclude=.from -cf - .) | tar -xf - -C "$dst"
    cp "$WSLD_ROOT/rices/_template-full/CLAUDE.md" "$WSLD_ROOT/rices/_template-full/RECIPES.md" "$dst/"
    if [ "$src" = "$WSLD_ROOT/rices/_template-full" ]; then   # a wallpaper to start with (LARP's own)
      mkdir -p "$dst/assets/wallpapers"; cp "$WSLD_ROOT/assets/wallpapers/larp-tide.jpg" "$dst/assets/wallpapers/" 2>/dev/null
    elif [ "$src" = "$BASE" ]; then                           # base takes its wallpaper from LARP: a copy of it
      mkdir -p "$dst/assets/wallpapers"; cp "$WSLD_ROOT/assets/wallpapers/larp-jade-tide.jpg" "$dst/assets/wallpapers/" 2>/dev/null
      rm -f "$dst/apply.sh"
      printf '\n[wallpaper]\npath = "assets/wallpapers"\n\n[[credits]]\nwhat    = "Wallpaper larp-jade-tide.jpg"\nauthor  = "LARP"\nlicense = "MIT"\n' >> "$dst/rice.toml"
    fi
    awk -v id="$2" -v au="$author" '
      /^\[/ { top = 1 }
      !top && /^id *=/      { sub(/"[^"]*"/, "\"" id "\"") }
      !top && /^name *=/    { sub(/"[^"]*"/, "\"" id "\"") }
      !top && /^version *=/ { sub(/"[^"]*"/, "\"0.1.0\"") }
      !top && /^author *=/  { sub(/"[^"]*"/, "\"" au "\"") }
      { gsub(/__ID__/, id); gsub(/__AUTHOR__/, au); print }' "$dst/rice.toml" > "$dst/rice.toml.new" && mv "$dst/rice.toml.new" "$dst/rice.toml"
    echo "Rice created: $dst"
    echo "  author = \"$author\" (change it in rice.toml, e.g. to your GitHub name)"
    echo "  1. rice apply $2          (installs what it needs and shows it)"
    echo "  2. rice dev $2            (every saved file is shown at once)"
    echo "  3. rice shot $2           (its preview, with the desktop as you want it shown)"
    echo "  4. rice check $2          (ready to share)" ;;
  connect)
    echo "On LARP Full, Claude Desktop reaches your rices over SSH. On Windows, in the LARP folder:"
    echo "  powershell -ExecutionPolicy Bypass -File legacy\\vm\\connect-claude.ps1"
    echo "Then quit Claude Desktop completely, open it again: + > Connectors lists \"larp-full\"." ;;
  kit)
    echo "The eww widget kit is made for LARP Lite (X11). On LARP Full, use waybar or quickshell (see rice new)."; exit 1 ;;
  *) exec bash "$WSLD_ROOT/extensions/ricing/rice" "$@" ;;
esac

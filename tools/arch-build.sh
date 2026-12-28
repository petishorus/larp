#!/usr/bin/env bash
# Nakaniwa maintenance (docs/MAINTENANCE.md): does Nakaniwa still build on Arch Linux?
# Runs as root in a throwaway Arch Linux (the CI's archlinux container, or `docker run --rm -it
# -v "$PWD":/nakaniwa -w /nakaniwa archlinux:base-devel bash tools/arch-build.sh latest`). Never on your
# Nakaniwa instance: it changes the system's packages.
#   pinned  the packages of the archive date of distros/arch/pins.env (what users get)
#   latest  today's Arch (what the next pin will look like: an early warning)
# Checks: every package the base asks for exists; the Hyprland version (pinned only); the
# aquamarine patch applies and builds; naka-stream and dxg-dmabuf-shim build; hyprbars builds for
# that Hyprland; the Lua config parses. Writes arch-<mode>.md (report) and arch-<mode>.versions
# (name version, for the upstream watch) in $OUT (default: ./out). Exit 1 if a check failed.
set -u
mode="${1:?usage: arch-build.sh pinned|latest}"
case "$mode" in pinned|latest) ;; *) echo "usage: arch-build.sh pinned|latest" >&2; exit 2 ;; esac
[ "$(id -u)" -eq 0 ] || { echo "arch-build.sh: run as root in a throwaway Arch container" >&2; exit 2; }
[ -f /etc/arch-release ] || { echo "arch-build.sh: not Arch Linux" >&2; exit 2; }
REPO="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${OUT:-$PWD/out}"; mkdir -p "$OUT"
report="$OUT/arch-$mode.md"; versions="$OUT/arch-$mode.versions"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
# shellcheck source=distros/arch/pins.env
. "$REPO/distros/arch/pins.env"
failed=0
log() { printf '\n==> %s\n' "$*"; }
result() {   # result <ok|fail|warn> <check> [detail]
  local icon=✅; [ "$1" = fail ] && { icon=❌; failed=1; }; [ "$1" = warn ] && icon=⚠️
  printf '| %s | %s | %s |\n' "$icon" "$2" "${3:-}" >> "$report"
  printf '%s %s %s\n' "$icon" "$2" "${3:-}"
}

if [ "$mode" = pinned ]; then title="Arch pinned to $NAKA_ARCHIVE_DATE"; else title="Arch of today ($(date -u +%Y-%m-%d))"; fi
printf '### %s\n\n| | Check | Detail |\n|---|---|---|\n' "$title" > "$report"

# Containers: pacman's download sandbox can fail without Landlock; checks are not needed here.
grep -q '^DisableSandbox' /etc/pacman.conf || sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf
sed -i 's/^#\?ParallelDownloads.*/ParallelDownloads = 8/' /etc/pacman.conf
if [ "$mode" = pinned ]; then
  printf 'Server = https://archive.archlinux.org/repos/%s/$repo/os/$arch\n' "$NAKA_ARCHIVE_DATE" > /etc/pacman.d/mirrorlist
  log "System to the archive of $NAKA_ARCHIVE_DATE"
  pacman -Syyuu --noconfirm >"$work/sync.log" 2>&1 || { tail -30 "$work/sync.log"; result fail "pacman -Syyuu on the archive" "see the job log"; exit 1; }
else
  log "System to today's Arch"
  pacman -Syu --noconfirm >"$work/sync.log" 2>&1 || { tail -30 "$work/sync.log"; result fail "pacman -Syu" "see the job log"; exit 1; }
fi

log "Every package the base asks for"
# setup-wsl.sh's want=( … ), the base look's [packages] and the components it needs
want=$(sed -n '/^want=(/,/)/p' "$REPO/distros/arch/setup-wsl.sh" | sed 's/#.*//; s/want=(//; s/)//')
pacman -S --needed --noconfirm python >/dev/null 2>&1
base=$(python3 -c 'import sys,tomllib; print(" ".join(tomllib.load(open(sys.argv[1],"rb")).get("packages",{}).get("pacman",[])))' \
  "$REPO/box/desktop/base/rice.toml")
missing=()
# shellcheck disable=SC2086
for p in $want $base waybar mako rofi quickshell; do pacman -Si "$p" >/dev/null 2>&1 || missing+=("$p"); done
if [ "${#missing[@]}" -eq 0 ]; then result ok "packages of the base" "all in the repositories"
else result fail "packages of the base" "missing: ${missing[*]}"; fi

log "Installing what the builds need"
# shellcheck disable=SC2086
pacman -S --needed --noconfirm base-devel git cmake patch curl lua hwdata hyprland hyprwayland-scanner \
  wayland-protocols lz4 mesa libxkbcommon pkgconf quickshell >"$work/install.log" 2>&1 \
  || { tail -30 "$work/install.log"; result fail "installing the build tools" "see the job log"; exit 1; }

ver() { pacman -Q "$1" 2>/dev/null | awk '{ sub(/-[0-9.]+$/, "", $2); print $2 }'; }
: > "$versions"
for p in hyprland aquamarine hyprutils hyprlang hyprgraphics hyprcursor quickshell mesa qt6-base \
         wayland waybar mako rofi ghostty firefox python; do
  v=$(pacman -Si "$p" 2>/dev/null | awk -F': ' '/^Version/ { print $2; exit }')
  echo "$p ${v:-?}" >> "$versions"
done
hv=$(ver hyprland); aqv=$(ver aquamarine)
if [ "$mode" = pinned ]; then
  if [ "$hv" = "$NAKA_HYPRLAND" ]; then result ok "Hyprland of the pin" "$hv"
  else result fail "Hyprland of the pin" "the archive gives $hv, pins.env says $NAKA_HYPRLAND"; fi
else
  result ok "versions" "Hyprland $hv, aquamarine $aqv, Quickshell $(ver quickshell), Mesa $(ver mesa)"
fi

log "aquamarine $aqv with box/linux/aquamarine-headless-d3d12.patch"
if git -c advice.detachedHead=false clone -q --depth 1 -b "v$aqv" https://github.com/hyprwm/aquamarine "$work/aq" 2>"$work/aq.log"; then
  if (cd "$work/aq" && patch -p1 --forward < "$REPO/box/linux/aquamarine-headless-d3d12.patch") >>"$work/aq.log" 2>&1; then
    result ok "aquamarine patch applies" "v$aqv"
    if (cd "$work/aq" && cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/opt/aqp \
          -DCMAKE_INSTALL_LIBDIR=lib && cmake --build build -j"$(nproc)") >>"$work/aq.log" 2>&1; then
      result ok "patched aquamarine builds" "v$aqv"
    else tail -40 "$work/aq.log"; result fail "patched aquamarine builds" "v$aqv: see the job log"; fi
  else cat "$work/aq.log"; result fail "aquamarine patch applies" "v$aqv: rebase the patch"; fi
else cat "$work/aq.log"; result fail "aquamarine source" "no tag v$aqv on github.com/hyprwm/aquamarine"; fi

log "naka-stream and dxg-dmabuf-shim"
if HOME="$work/home" bash "$REPO/box/linux/build.sh" >"$work/stream.log" 2>&1; then result ok "naka-stream and the shim build"
else tail -40 "$work/stream.log"; result fail "naka-stream and the shim build" "see the job log"; fi

log "hyprbars for Hyprland $hv (as box/desktop/plugins.sh does)"
src=""
for t in "v$hv" "v${hv%.*}.0" main; do
  rm -rf "$work/hp"
  git clone -q --depth 1 -b "$t" https://github.com/hyprwm/hyprland-plugins "$work/hp" >/dev/null 2>&1 && { src=$t; break; }
done
# Nakaniwa's fixes to the source, exactly as naka-plugins applies them
[ -n "$src" ] && SRC="$work/hp" bash -c 'eval "$(sed -n "/^patch_src()/,/^}/p" "$1")"; patch_src' _ "$REPO/box/desktop/plugins.sh"
if [ -z "$src" ]; then result fail "hyprbars" "hyprland-plugins could not be downloaded"
elif (cd "$work/hp/hyprbars" && make all) >"$work/hb.log" 2>&1; then
  if [ "$src" != main ]; then result ok "hyprbars builds" "source $src"
  else result warn "hyprbars builds" "no tag v$hv nor v${hv%.*}.0: built from main"; fi
else tail -40 "$work/hb.log"; result fail "hyprbars builds" "source $src: see the job log"; fi

log "Lua config"
lerr=""
for f in "$REPO/box/desktop/hyprland.lua" "$REPO"/box/desktop/base/assets/hypr/*.lua "$REPO"/rices/*/assets/hypr/*.lua; do
  [ -f "$f" ] || continue
  luac -p "$f" 2>>"$work/lua.log" || lerr+=" ${f#"$REPO"/}"
done
if [ -z "$lerr" ]; then result ok "Lua config parses"; else cat "$work/lua.log"; result fail "Lua config parses" "$lerr"; fi

echo; cat "$report"
exit "$failed"

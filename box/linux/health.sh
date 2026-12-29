#!/usr/bin/env bash
# =============================================================================
#  The Box's health check of one Nakaniwa instance (decision 0017, step 5), run inside it by
#  `naka check` and after `naka update` (box/windows/naka.ps1):
#    bash box/linux/health.sh            the pieces are there, the look is in place and every
#                                        installed extension passes its check.sh (naka-ext check)
#    bash box/linux/health.sh --start    also start Hyprland on the GPU if it is not running
#                                        (session.sh --hyprland-only), check it answers, and
#                                        stop it again
#  One line per check (ok / FAIL), exit code 0 only if every check passed. Changes nothing but
#  starting Hyprland for a moment with --start.
# =============================================================================
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
BUILD="${NAKA_BUILD:-$HOME/.cache/naka-stream}"
AQ_LIB="${AQ_LIB:-/opt/aqp/lib}"
export PATH="$HOME/.local/bin:$PATH"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
start=0
[ "${1:-}" = --start ] && start=1
bad=0
ok()   { printf '  ok    %s\n' "$1"; }
fail() { printf '  FAIL  %s\n' "$1"; bad=1; }
check() { # check <label> <command…>
  local label=$1; shift
  if "$@" >/dev/null 2>&1; then ok "$label"; else fail "$label"; fi
}

check "Hyprland $(Hyprland --version 2>/dev/null | head -1 | awk '{print $2}')" command -v Hyprland
check "patched aquamarine ($AQ_LIB)" test -e "$AQ_LIB/libaquamarine.so"
check "GPU render node /dev/dri/renderD128 (WSL 3.0.5 or later)" test -e /dev/dri/renderD128
check "naka-stream and dxg-dmabuf-shim built" test -x "$BUILD/naka-stream" -a -e "$BUILD/dxg-dmabuf-shim.so"
for c in qs naka-look naka-session naka-menu naka-settings; do check "$c" command -v "$c"; done
check "protected base ~/.config/hypr/hyprland.lua" test -s "$HOME/.config/hypr/hyprland.lua"
look=$(naka-look current 2>/dev/null)
if [ -n "$look" ]; then ok "look in place: $look"; else fail "look in place (naka-look current)"; fi
if GALLIUM_DRIVER=d3d12 eglinfo -B -p surfaceless 2>/dev/null | grep -q 'OpenGL ES profile renderer.*D3D12'; then
  ok "GPU: Mesa d3d12"
else
  fail "GPU: Mesa d3d12 (eglinfo -B -p surfaceless)"
fi
# Ghostty draws with OpenGL 4.3 or newer; d3d12 offers what the GPU and its Windows driver allow.
# Less is not a failure: naka-terminal forces 4.3 for Ghostty when only unused extensions are
# missing (old GPUs), else draws it with the CPU (naka-terminal --report).
glv=$(GALLIUM_DRIVER=d3d12 eglinfo -B -p surfaceless 2>/dev/null \
  | sed -n 's/^OpenGL core profile version: \([0-9]*\.[0-9]*\).*/\1/p' | head -1)
if awk -v v="$glv" 'BEGIN { split(v, a, "."); exit !((a[1] > 4) || (a[1] == 4 && a[2] >= 3)) }'; then
  ok "terminal: Ghostty on the GPU (OpenGL $glv)"
elif [ "$(cut -d' ' -f1 "$HOME/.cache/nakaniwa/terminal-mode" 2>/dev/null)" = gpu-compat ]; then
  ok "terminal: Ghostty on the GPU (the GPU offers OpenGL $glv, 4.3 forced for Ghostty)"
else
  ok "terminal: Ghostty drawn by the CPU or 4.3 forced on the GPU (the GPU offers OpenGL ${glv:-none}; naka-terminal --report)"
fi
check "naka-terminal" command -v naka-terminal
[ -s "$HOME/.cache/nakaniwa/terminal-fallback" ] && \
  ok "terminal: $(cut -d' ' -f1 "$HOME/.cache/nakaniwa/terminal-mode" 2>/dev/null) for now, Ghostty failed once (tried again after 30 min or at the next Nakaniwa start)"
# Each installed extension's own checks (extension contract v0: naka-ext runs its check.sh)
if command -v naka-ext >/dev/null; then
  naka-ext check || bad=1
elif [ -x "$HOME/.local/bin/rice" ]; then
  ok "extension: Ricing (rice; naka-ext comes with the next naka update)"
else
  ok "extensions: none"
fi

running() { hyprctl instances -j 2>/dev/null | grep -q '"instance"'; }
started=0
if [ "$start" = 1 ] && ! running; then
  bash "$here/session.sh" --full --hyprland-only >/dev/null 2>&1
  started=1
fi
# A Hyprland started here is stopped at the end: with no window attached it spins at ~100 % of a
# core (DEVELOPING.md), and Nakaniwa.exe starts its own when it opens.
stop_started() {
  [ "$started" = 1 ] || return 0
  pkill -x start-hyprland; pkill -x Hyprland; sleep 1; pkill -9 -x Hyprland
  return 0
}
trap stop_started EXIT
if running; then
  sig=$(hyprctl instances -j | jq -r '.[0].instance')
  if HYPRLAND_INSTANCE_SIGNATURE=$sig hyprctl monitors -j 2>/dev/null | grep -q '"name": "NAKA-1"'; then
    ok "Hyprland runs, output NAKA-1"
  else
    fail "Hyprland runs but has no output NAKA-1"
  fi
elif [ "$start" = 1 ]; then
  fail "Hyprland did not start (~/.cache/nakaniwa/hyprland.log)"
else
  ok "Hyprland not running (Nakaniwa.exe starts it)"
fi
exit $bad

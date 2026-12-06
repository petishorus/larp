#!/usr/bin/env bash
# =============================================================================
#  larp-look — the Box's default look, without any extension (decision 0017, step 4)
#    larp-look base      apply "Jade & Tide" (box/desktop/base): the look of a fresh LARP
#    larp-look current   the id of the look in place ("base" or a rice of the Ricing extension)
#  Installed as ~/.local/bin/larp-look by distros/arch/setup-wsl.sh. The Ricing extension's
#  `rice apply` / `rice reset` use the same engine (look.sh) for any rice.
# =============================================================================
set -uo pipefail
export WSLD_ROOT="${WSLD_ROOT:-$HOME/.local/share/wsl-desktop}"
# shellcheck disable=SC1091
. "$WSLD_ROOT/box/desktop/look/look.sh"
LOG="$CACHE/look.log"

case "${1:-}" in
  base)
    echo "=== larp-look base — $(date) ===" > "$LOG"
    ( apply_full "$WSLD_ROOT/box/desktop/base" ) 2>&1 | tee -a "$LOG" ;;
  current)
    cat "$STATE/current" 2>/dev/null || echo base ;;
  *)
    echo "Usage: larp-look base | current"; exit 1 ;;
esac

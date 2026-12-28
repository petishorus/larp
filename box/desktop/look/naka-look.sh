#!/usr/bin/env bash
# =============================================================================
#  naka-look — the Box's default look, without any extension (decision 0017, step 4)
#    naka-look base      apply "Jade & Tide" (box/desktop/base): the look of a fresh Nakaniwa
#    naka-look current   the id of the look in place ("base" or a rice of the Ricing extension)
#  Installed as ~/.local/bin/naka-look by distros/arch/setup-wsl.sh. The Ricing extension's
#  `rice apply` / `rice reset` use the same engine (look.sh) for any rice.
# =============================================================================
set -uo pipefail
export NAKA_ROOT="${NAKA_ROOT:-$HOME/.local/share/nakaniwa}"
# shellcheck disable=SC1091
. "$NAKA_ROOT/box/desktop/look/look.sh"
LOG="$CACHE/look.log"

case "${1:-}" in
  base)
    echo "=== naka-look base — $(date) ===" > "$LOG"
    ( apply_full "$NAKA_ROOT/box/desktop/base" ) 2>&1 | tee -a "$LOG" ;;
  current)
    cat "$STATE/current" 2>/dev/null || echo base ;;
  *)
    echo "Usage: naka-look base | current"; exit 1 ;;
esac

#!/usr/bin/env bash
# shellcheck shell=bash
# =============================================================================
#  Nakaniwa — extensions/ricing/lib.sh
#  The Ricing extension applies rices with the Box's look engine (box/desktop/look/look.sh,
#  decision 0017 step 4): the same engine the Box uses for the default look. This file adds
#  what only the extension needs: KIT, the full ricekit (check, info, shot, fetch…).
# =============================================================================
NAKA_ROOT="${NAKA_ROOT:-$HOME/.local/share/nakaniwa}"
# shellcheck disable=SC1091
. "$NAKA_ROOT/box/desktop/look/look.sh"
# shellcheck disable=SC2034
KIT="$NAKA_ROOT/extensions/ricing/ricekit.py"

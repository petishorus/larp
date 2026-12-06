#!/usr/bin/env bash
# =============================================================================
#  Ricing extension — check (inside the LARP instance, as the normal user; extension contract v0)
#  Run by `larp-ext check` (so by `larp check` on Windows). One line per check, exit code 0 only
#  if every check passed. Changes nothing.
# =============================================================================
set -uo pipefail
W="${WSLD_ROOT:-$HOME/.local/share/wsl-desktop}"
bad=0
ok()   { printf '  ok    %s\n' "$1"; }
fail() { printf '  FAIL  %s\n' "$1"; bad=1; }

rice="$HOME/.local/bin/rice"
if [ "$(readlink -f "$rice" 2>/dev/null)" = "$(readlink -f "$W/extensions/ricing/rice")" ]; then
  ok "rice command (~/.local/bin/rice)"
else
  fail "rice command (~/.local/bin/rice should link to $W/extensions/ricing/rice)"
fi
if n=$(WSLD_ROOT="$W" bash "$W/extensions/ricing/rice" list 2>/dev/null | grep -c .); then
  ok "rice list answers ($n lines)"
else
  fail "rice list"
fi
cur=$(cat "$HOME/.config/wsl-desktop/current" 2>/dev/null || echo base)
if [ "$cur" != base ]; then
  d=""
  for c in "$HOME/.config/wsl-desktop/rices/$cur" "$W/rices/$cur"; do [ -f "$c/rice.toml" ] && { d=$c; break; }; done
  if [ -z "$d" ]; then
    fail "the rice in place ($cur) is not found"
  elif python3 "$W/extensions/ricing/ricekit.py" check "$d" --draft >/dev/null 2>&1; then
    ok "the rice in place ($cur) passes rice check"
  else
    fail "the rice in place ($cur) fails rice check (rice check $cur)"
  fi
fi
if printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}' \
   | WSLD_ROOT="$W" timeout 20 python3 "$W/extensions/ricing/rice-mcp.py" 2>/dev/null | grep -q '"serverInfo"'; then
  ok "MCP server answers (rice connect)"
else
  fail "MCP server answers (python3 $W/extensions/ricing/rice-mcp.py)"
fi
exit $bad

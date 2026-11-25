#!/usr/bin/env bash
# Checks to run before committing (the CI runs the same ones):
#   shell syntax + ShellCheck (errors), Python, PowerShell encoding (one UTF-8 BOM, CRLF),
#   every rice, README gallery, and a smoke test of the rice command in a temporary HOME.
set -u; cd "$(dirname "$0")/.."; ok=1
fail() { echo "  ✗ $*"; ok=0; }

SH=(linux/*.sh linux/rice linux/base/*.sh linux/components/*.sh rices/*/*.sh rices/*/assets/eww/scripts/*.sh tools/*.sh)
for f in "${SH[@]}"; do [ -f "$f" ] && { bash -n "$f" || fail "syntax: $f"; }; done
if command -v shellcheck >/dev/null; then
  shellcheck -S error -e SC1091 "${SH[@]}" || fail "shellcheck"
else
  echo "  (shellcheck not installed: sudo apt install shellcheck — the CI runs it anyway)"
fi

for f in linux/*.py rices/*/assets/eww/scripts/*.py; do
  [ -f "$f" ] && { python3 -c 'import ast,sys; ast.parse(open(sys.argv[1]).read(), sys.argv[1])' "$f" || fail "python: $f"; }
done

for f in windows/*.ps1; do
  python3 - "$f" <<'PY' || ok=0
import sys; b=open(sys.argv[1],'rb').read()
if not b.startswith(b'\xef\xbb\xbf') or b[3:].startswith(b'\xef\xbb\xbf'): print("  ✗ BOM:", sys.argv[1]); sys.exit(1)
if b'\n' in b.replace(b'\r\n', b''): print("  ✗ line endings (need CRLF):", sys.argv[1]); sys.exit(1)
PY
done

mapfile -t RICES < <(ls -d rices/*/ | grep -v '/_')
python3 linux/ricekit.py check "${RICES[@]}" >/dev/null || { python3 linux/ricekit.py check "${RICES[@]}"; ok=0; }
python3 linux/ricekit.py gallery --check >/dev/null || fail "README gallery out of date: python3 linux/ricekit.py gallery"

# Smoke test: the path a newcomer follows (new -> check -> info -> install -> update -> remove)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
(
  set -e
  export HOME="$T/home" WSLD_ROOT="$PWD"; mkdir -p "$HOME"; unset XRDP_SESSION WSLD_TRANSPORT
  R="$HOME/.config/wsl-desktop/rices"
  bash linux/rice new demo >/dev/null
  grep -q 'id *= *"demo"' "$R/demo/rice.toml"
  bash linux/rice list | grep -q demo
  cp rices/base/preview.jpg "$R/demo/"
  bash linux/rice check demo >/dev/null
  # info must work for every bundled rice and for a rice with [eww] but no requires
  for d in "${RICES[@]}"; do bash linux/rice info "$d" >/dev/null; done
  cp -r "$R/demo" "$T/demo2"; sed -i 's/^id .*/id = "demo2"/' "$T/demo2/rice.toml"
  printf '\n[eww]\nopen = ["bar"]\n' >> "$T/demo2/rice.toml"
  python3 linux/ricekit.py info "$T/demo2" >/dev/null
  sed -i '/^\[eww\]/,$d' "$T/demo2/rice.toml"
  # install from a relative path, then update from elsewhere
  (cd "$T" && bash "$OLDPWD/linux/rice" install ./demo2 --yes >/dev/null)
  case "$(cat "$R/demo2/.source")" in /*) ;; *) echo "  ✗ .source is not absolute"; exit 1 ;; esac
  (cd / && bash "$OLDPWD/linux/rice" update demo2 >/dev/null <<< y)
  test -f "$R/demo2/rice.toml"
  # installing a rice onto itself must not delete it
  python3 linux/ricekit.py install "$R/demo2" "$R" --yes >/dev/null 2>&1 || true
  test -f "$R/demo2/rice.toml"
  # dev / shot refuse to run outside the desktop
  for c in shot dev; do
    if DISPLAY=:0 bash linux/rice "$c" demo >/dev/null 2>&1; then echo "  ✗ rice $c ran outside the desktop"; exit 1; fi
  done
  # export to a folder of its own (README + .gitignore, no .source), never over an existing rice
  bash linux/rice export demo2 "$T/exp" >/dev/null
  test -f "$T/exp/rice.toml" && test -f "$T/exp/README.md" && test -f "$T/exp/.gitignore" && test ! -e "$T/exp/.source"
  grep -q "rice install" "$T/exp/README.md"
  if bash linux/rice export demo2 "$T/exp" >/dev/null 2>&1; then echo "  ✗ export overwrote a rice"; exit 1; fi
  python3 linux/ricekit.py check "$T/exp" >/dev/null 2>&1 || { python3 linux/ricekit.py check "$T/exp"; exit 1; }
  echo y | bash linux/rice remove demo2 >/dev/null; test ! -e "$R/demo2"
  # widgets starter (eww kit) and a copy of a bundled rice must pass the checks
  bash linux/rice new kitdemo --widgets >/dev/null; cp rices/base/preview.jpg "$R/kitdemo/"
  bash linux/rice check kitdemo >/dev/null || { bash linux/rice check kitdemo; exit 1; }
  bash linux/rice new likedemo --like command-center >/dev/null; cp rices/base/preview.jpg "$R/likedemo/"
  grep -q 'id *= *"likedemo"' "$R/likedemo/rice.toml"
  bash linux/rice check likedemo >/dev/null || { bash linux/rice check likedemo; exit 1; }
  # ask / take: the chat round trip, with a path outside the rice refused, and undo
  python3 linux/ricekit.py bundle "$R/kitdemo" | grep -q "=== FILE: rice.toml ==="
  printf '=== FILE: notes.txt ===\nhi\n=== END FILE ===\n=== FILE: ../x.txt ===\nno\n=== END FILE ===\n' > "$T/ans"
  bash linux/rice take kitdemo "$T/ans" >/dev/null
  test -f "$R/kitdemo/notes.txt" && test ! -e "$R/x.txt"
  bash linux/rice take kitdemo --undo >/dev/null; test ! -e "$R/kitdemo/notes.txt"
  # MCP server (rice connect): handshake, a write inside the rice, a refused path, undo
  printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}' \
    '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' \
    '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"write_file","arguments":{"rice":"kitdemo","path":"notes.txt","content":"hi"}}}' \
    '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"read_file","arguments":{"rice":"kitdemo","path":"../../x"}}}' \
    '{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"undo","arguments":{"rice":"kitdemo"}}}' \
    | python3 linux/rice-mcp.py > "$T/mcp.out"
  python3 - "$T/mcp.out" <<'PY'
import json, sys
r = {m["id"]: m["result"] for m in map(json.loads, open(sys.argv[1]))}
assert r[1]["serverInfo"]["name"] == "wsl-desktop" and len(r[2]["tools"]) >= 10
assert not r[3]["isError"] and r[4]["isError"] and not r[5]["isError"]
PY
  test ! -e "$R/kitdemo/notes.txt"
) || fail "rice command smoke test (rerun: bash -x tools/check.sh)"

[ "$ok" = 1 ] && echo "All checks passed." || { echo "Checks FAILED."; exit 1; }

#!/usr/bin/env bash
# Checks to run before committing (the CI runs the same ones):
#   shell syntax + ShellCheck (errors), Python, PowerShell encoding (one UTF-8 BOM, CRLF),
#   every rice, README gallery, and smoke tests of the rice command in a temporary HOME.
#   The latest commits carry no AI signature.
#   legacy/ (LARP Lite, the VM) gets a syntax check only.
set -u; cd "$(dirname "$0")/.."; ok=1
fail() { echo "  ✗ $*"; ok=0; }

shopt -s nullglob
SH=(extensions/ricing/rice extensions/ricing/*.sh extensions/ricing/app/*.sh box/desktop/*.sh box/desktop/look/*.sh box/desktop/look/components/*.sh box/desktop/base/*.sh rices/*/*.sh tools/*.sh
    box/linux/*.sh distros/arch/*.sh)
shopt -u nullglob
for f in "${SH[@]}"; do [ -f "$f" ] && { bash -n "$f" || fail "syntax: $f"; }; done
if command -v shellcheck >/dev/null; then
  shellcheck -S error -e SC1091 "${SH[@]}" || fail "shellcheck"
else
  echo "  (shellcheck not installed: sudo apt install shellcheck — the CI runs it anyway)"
fi

for f in extensions/ricing/*.py box/desktop/*.py box/desktop/look/*.py box/linux/*.py tools/*.py; do
  [ -f "$f" ] && { python3 -c 'import ast,sys; ast.parse(open(sys.argv[1]).read(), sys.argv[1])' "$f" || fail "python: $f"; }
done

for f in box/windows/*.ps1; do
  python3 - "$f" <<'PY' || ok=0
import sys; b=open(sys.argv[1],'rb').read()
if not b.startswith(b'\xef\xbb\xbf') or b[3:].startswith(b'\xef\xbb\xbf'): print("  ✗ BOM:", sys.argv[1]); sys.exit(1)
if b'\n' in b.replace(b'\r\n', b''): print("  ✗ line endings (need CRLF):", sys.argv[1]); sys.exit(1)
PY
done

# no AI signature in the latest commits (CLAUDE.md, *Rules that always apply*)
signed=$(git log -50 --format='%h %ae %ce %(trailers:key=Co-Authored-By,valueonly,separator=%x20) %(trailers:key=Claude-Session,separator=%x20)' 2>/dev/null \
  | grep -iE 'noreply@anthropic\.com|claude-session' | cut -d' ' -f1 | tr '\n' ' ')
[ -z "$signed" ] || fail "commits signed by an AI (author, committer or trailer), rewrite them before pushing: $signed"

# legacy/ (LARP Lite and the VM, set aside by decision 0017): syntax only
while IFS= read -r f; do bash -n "$f" || fail "syntax: $f"; done < <(find legacy -name '*.sh')
while IFS= read -r f; do
  python3 -c 'import ast,sys; ast.parse(open(sys.argv[1]).read(), sys.argv[1])' "$f" || fail "python: $f"
done < <(find legacy -name '*.py')

# the rices of the repository (git ls-files): a personal rice left untracked in rices/ is not checked
mapfile -t RICES < <(git ls-files 'rices/*/rice.toml' 2>/dev/null | xargs -r -n1 dirname | grep -v '/_' | sort -u)
if [ "${#RICES[@]}" -gt 0 ]; then
  python3 extensions/ricing/ricekit.py check "${RICES[@]}" >/dev/null || { python3 extensions/ricing/ricekit.py check "${RICES[@]}"; ok=0; }
fi
python3 extensions/ricing/ricekit.py gallery --check >/dev/null || fail "README gallery out of date: python3 extensions/ricing/ricekit.py gallery"
python3 extensions/ricing/ricekit.py check box/desktop/base --draft >/dev/null || { python3 extensions/ricing/ricekit.py check box/desktop/base --draft; ok=0; }

# Smoke test of the shared rice commands (new, check, install, update, export, remove, take, MCP)
# on Nakaniwa's engine (engine = "full"), without a desktop
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
# (each block runs with set -e: "( … ) || fail" would switch it off inside)
(
  set -e
  export HOME="$T/home" NAKA_ROOT="$PWD"; mkdir -p "$HOME/.config/nakaniwa"
  R="$HOME/.config/nakaniwa/rices"
  bash extensions/ricing/rice new demo >/dev/null
  grep -q 'id *= *"demo"' "$R/demo/rice.toml"
  bash extensions/ricing/rice list | grep -q demo
  cp docs/showcase.jpg "$R/demo/preview.jpg"
  bash extensions/ricing/rice check demo >/dev/null || { bash extensions/ricing/rice check demo; exit 1; }
  cp -r "$R/demo" "$T/demo2"; sed -i 's/^id .*/id = "demo2"/' "$T/demo2/rice.toml"
  # install from a relative path, then update from elsewhere
  (cd "$T" && bash "$OLDPWD/extensions/ricing/rice" install ./demo2 --yes >/dev/null)
  case "$(cat "$R/demo2/.source")" in /*) ;; *) echo "  ✗ .source is not absolute"; exit 1 ;; esac
  (cd / && bash "$OLDPWD/extensions/ricing/rice" update demo2 >/dev/null <<< y)
  test -f "$R/demo2/rice.toml"
  # installing a rice onto itself must not delete it
  python3 extensions/ricing/ricekit.py install "$R/demo2" "$R" --yes >/dev/null 2>&1 || true
  test -f "$R/demo2/rice.toml"
  # a rice of the user is never replaced by an installed one of the same name: that one gets another
  # name; the same source again is an update, and the copy it replaces is kept as a version
  echo mine > "$R/demo/precious.txt"; cp -r "$R/demo" "$T/other"; rm "$T/other/precious.txt"
  python3 extensions/ricing/ricekit.py install "$T/other" "$R" --yes >/dev/null
  test -f "$R/demo/precious.txt" && grep -q '^id *= *"demo-2"' "$R/demo-2/rice.toml"
  echo edited > "$R/demo-2/edited.txt"
  python3 extensions/ricing/ricekit.py install "$T/other" "$R" --yes >/dev/null
  test ! -e "$R/demo-3" && test ! -e "$R/demo-2/edited.txt"
  tar -tzf "$HOME"/.local/share/nakaniwa-rices/versions/demo-2/*.tar.gz | grep -q edited.txt
  # Make a rice has no terminal to answer in: stage says what the rice runs, install-staged installs it
  printf 'os.execute("id")\n' >> "$T/other/assets/hypr/rice.lua"; printf '#!/bin/bash\ncurl x "\033[2K"\n' > "$T/other/apply.sh"
  bash extensions/ricing/app/app.sh stage "$T/other" < /dev/null > "$T/stage.json"
  python3 - "$T/stage.json" <<'PY'
import json, sys
j = json.load(open(sys.argv[1]))
assert j.get("as") == "demo-2" and j["replaces"], j
assert {"apply.sh", "hyprland"} <= {c["kind"] for c in j["code"]}, j["code"]
assert any(f["file"].endswith("rice.lua") for f in j["flags"]) and any("hidden" in f["why"] for f in j["flags"]), j["flags"]
assert "\x1b" not in json.dumps(j, ensure_ascii=False)
PY
  test "$(bash extensions/ricing/app/app.sh install < /dev/null)" = demo-2
  bash extensions/ricing/app/app.sh stage 'Q:\no such folder' < /dev/null | grep -q '"error"'
  rm -rf "$R/demo-2" "$R/demo/precious.txt" "$T/other"
  # an AI can read every text file it can write (Quickshell's panels, shaders)
  python3 -c 'import sys; sys.path.insert(0, "extensions/ricing"); import ricekit as r
missing = r.ALLOWED_EXT - r.TEXT_EXT - set(r.IMAGE_EXT) - {".gif", ".ttf", ".otf"}
sys.exit(f"  ✗ text files an AI cannot read: {missing}" if missing else 0)'
  # dev / shot refuse to run outside the desktop
  for c in shot dev; do
    if bash extensions/ricing/rice "$c" demo >/dev/null 2>&1; then echo "  ✗ rice $c ran outside the desktop"; exit 1; fi
  done
  # export to a folder of its own (README + .gitignore, no .source), never over an existing rice
  bash extensions/ricing/rice export demo2 "$T/exp" >/dev/null
  test -f "$T/exp/rice.toml" && test -f "$T/exp/README.md" && test -f "$T/exp/.gitignore" && test ! -e "$T/exp/.source"
  grep -q "rice install" "$T/exp/README.md"
  if bash extensions/ricing/rice export demo2 "$T/exp" >/dev/null 2>&1; then echo "  ✗ export overwrote a rice"; exit 1; fi
  python3 extensions/ricing/ricekit.py check "$T/exp" --draft >/dev/null 2>&1 || { python3 extensions/ricing/ricekit.py check "$T/exp" --draft; exit 1; }
  echo y | bash extensions/ricing/rice remove demo2 >/dev/null; test ! -e "$R/demo2"
  # ask / take: the chat round trip, with a path outside the rice refused, and undo
  python3 extensions/ricing/ricekit.py bundle "$R/demo" | grep -q "=== FILE: rice.toml ==="
  printf '=== FILE: notes.txt ===\nhi\n=== END FILE ===\n=== FILE: ../x.txt ===\nno\n=== END FILE ===\n' > "$T/ans"
  bash extensions/ricing/rice take demo "$T/ans" >/dev/null
  test -f "$R/demo/notes.txt" && test ! -e "$R/x.txt"
  bash extensions/ricing/rice take demo --undo >/dev/null; test ! -e "$R/demo/notes.txt"
  # rice chat's answers: EDIT (search / replace, spaces ignored), NEED, an answer cut off
  python3 extensions/ricing/ricekit.py bundle "$R/demo" --compact | grep -q "SHORT GUIDE"
  python3 extensions/ricing/ricekit.py bundle "$R/demo" --file guide | grep -q "FULL NAKANIWA DOCUMENTATION"
  python3 extensions/ricing/ricekit.py bundle "$R/demo" --file logs | grep -q "RECENT LOGS"
  printf '=== FILE: notes.txt ===\n```\na  =  1\nb = 2\n```\n=== END FILE ===\n' > "$T/ans"
  bash extensions/ricing/rice take demo "$T/ans" >/dev/null
  printf '=== EDIT: notes.txt ===\n```\n<<<<<<< SEARCH\na = 1\n=======\na = 3\n>>>>>>> REPLACE\n```\n=== END EDIT ===\n=== NEED: rice.toml ===\n' > "$T/ans"
  bash extensions/ricing/rice take demo "$T/ans" >/dev/null
  grep -qx "a = 3" "$R/demo/notes.txt" && grep -qx "rice.toml" "$HOME/.cache/nakaniwa/take-backup/demo.needs"
  printf '=== FILE: notes.txt ===\n```\ncut\n' > "$T/ans"
  if bash extensions/ricing/rice take demo "$T/ans" >/dev/null 2>&1; then echo "  ✗ an answer cut off was taken"; exit 1; fi
  grep -qx "a = 3" "$R/demo/notes.txt"
  rm -f "$R/demo/notes.txt"
  # rice make (the "Make a rice" dialogs), with stub dialogs and terminal: a new rice, an agent
  mkdir -p "$T/stub"; printf '%s\n' "New rice: from the template" "Make Test" "An agent or an editor" > "$T/stub/answers"
  printf '#!/bin/bash\ncat >/dev/null; n=$(( $(cat "%s/n" 2>/dev/null || echo 0) + 1 )); echo $n > "%s/n"; sed -n "${n}p" "%s/answers"\n' \
    "$T/stub" "$T/stub" "$T/stub" > "$T/stub/rofi"
  printf '#!/bin/bash\necho "$*" >> "%s/term"\n' "$T/stub" > "$T/stub/ghostty"; printf '#!/bin/bash\n' > "$T/stub/notify-send"
  chmod +x "$T/stub"/*
  PATH="$T/stub:$PATH" bash extensions/ricing/make.sh
  # the terminals are started in the background: leave them a moment
  for _ in $(seq 50); do grep -qs "rice dev make-test" "$T/stub/term" && break; sleep 0.1; done
  test -f "$R/make-test/rice.toml" && grep -q "rice dev make-test" "$T/stub/term"
  rm -rf "$R/make-test"
  # a new chat goes on from the earlier one (rice chat, key n)
  RICE_HISTORY="- made it orange" python3 extensions/ricing/ricekit.py bundle "$R/demo" --compact | grep -q "WHAT WE DID SO FAR"
  # rice get / key i: a file of this PC goes into assets/, its size in pixels is told
  python3 -c 'import struct, zlib, sys
row = b"\0" + b"\x10\x20\x30" * 40
idat = zlib.compress(row * 30)
ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
open(sys.argv[1], "wb").write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", 40, 30, 8, 2, 0, 0, 0)) + ch(b"IDAT", idat) + ch(b"IEND", b""))' "$T/my image.png"
  python3 extensions/ricing/ricekit.py get "$R/demo" "$T/my image.png" assets/wallpapers/ | grep -q "40×30"
  test -f "$R/demo/assets/wallpapers/my-image.png" && rm -f "$R/demo/assets/wallpapers/my-image.png"
  # MCP server (rice connect): handshake, a write inside the rice, a refused path, undo
  printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}' \
    '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' \
    '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"write_file","arguments":{"rice":"demo","path":"notes.txt","content":"hi"}}}' \
    '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"read_file","arguments":{"rice":"demo","path":"../../x"}}}' \
    '{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"undo","arguments":{"rice":"demo"}}}' \
    | python3 extensions/ricing/rice-mcp.py > "$T/mcp.out"
  python3 - "$T/mcp.out" <<'PY'
import json, sys
r = {m["id"]: m["result"] for m in map(json.loads, open(sys.argv[1]))}
assert r[1]["serverInfo"]["name"] == "nakaniwa" and len(r[2]["tools"]) >= 10 and any(t["name"] == "screenshot" for t in r[2]["tools"])
assert not r[3]["isError"] and r[4]["isError"] and not r[5]["isError"]
PY
  test ! -e "$R/demo/notes.txt"
)
[ $? = 0 ] || fail "rice command smoke test (rerun: bash -x tools/check.sh)"

# Nakaniwa's engine (engine = "full"): new, --like base, full-write, refusals, MCP guide, without a desktop
(
  set -e
  export HOME="$T/full" NAKA_ROOT="$PWD"; mkdir -p "$HOME/.config/nakaniwa"
  R="$HOME/.config/nakaniwa/rices"
  bash extensions/ricing/rice new fdemo >/dev/null
  grep -q 'engine *= *"full"' "$R/fdemo/rice.toml" && test -f "$R/fdemo/assets/wallpapers/naka-tide.jpg"
  python3 extensions/ricing/ricekit.py check "$R/fdemo" --draft >/dev/null || { python3 extensions/ricing/ricekit.py check "$R/fdemo" --draft; exit 1; }
  bash extensions/ricing/rice list | grep -q fdemo
  # a LARP Lite rice (no engine = "full", set aside by decision 0017): not listed, not applied, not installed
  mkdir -p "$R/oldlite"
  printf 'schema = 2\nid = "oldlite"\nname = "x"\nversion = "1.0"\nauthor = "x"\ndescription = "x"\nlicense = "MIT"\n' \
    > "$R/oldlite/rice.toml"
  if bash extensions/ricing/rice list | grep -q oldlite; then echo "  ✗ a LARP Lite rice listed"; exit 1; fi
  if bash extensions/ricing/rice apply oldlite >/dev/null 2>&1; then echo "  ✗ a LARP Lite rice applied"; exit 1; fi
  if python3 extensions/ricing/ricekit.py check "$R/oldlite" --draft >/dev/null; then echo "  ✗ a LARP Lite rice passed the check"; exit 1; fi
  if python3 extensions/ricing/ricekit.py install "$R/oldlite" "$T/inst" --yes >/dev/null 2>&1; then
    echo "  ✗ a LARP Lite rice installed"; exit 1
  fi
  # credits: each picture needs its own. A warning while the rice is being made, an error to share it
  cp -r "$R/fdemo" "$R/fcred"; sed -i 's/^id *=.*/id = "fcred"/' "$R/fcred/rice.toml"
  cp "$R/fcred/assets/wallpapers/naka-tide.jpg" "$R/fcred/assets/wallpapers/from-the-web.jpg"
  K="python3 extensions/ricing/ricekit.py"
  $K check "$R/fcred" --draft > "$T/cred" || { cat "$T/cred"; exit 1; }
  grep -q 'from-the-web.jpg' "$T/cred"
  if $K check "$R/fcred" > "$T/cred"; then echo "  ✗ a picture without a credit can be shared"; exit 1; fi
  grep -q 'from-the-web.jpg' "$T/cred"
  # Make a rice: names and pictures with accents, quotes, spaces
  A="bash extensions/ricing/app/app.sh"; mkdir -p "$HOME/.cache/nakaniwa"
  test "$($A new 'Café d'"'"'été "doré"' template)" = cafe-dete-dore
  python3 - "$R/cafe-dete-dore/rice.toml" <<'PY'
import sys, tomllib
assert tomllib.load(open(sys.argv[1], "rb"))["name"] == 'Café d\'été "doré"'
PY
  cp "$R/fcred/assets/wallpapers/naka-tide.jpg" "$T/Été à la mer (2).jpg"
  F=$($A add cafe-dete-dore "$T/Été à la mer (2).jpg"); test "$F" = "assets/wallpapers/Été-à-la-mer-2.jpg"
  $A credit cafe-dete-dore "$F" "Zoé" "my own"; $A wallpaper cafe-dete-dore "$F"
  $K check "$R/cafe-dete-dore" --draft > "$T/cafe" || { cat "$T/cafe"; exit 1; }
  python3 - "$R/cafe-dete-dore/rice.toml" "$F" <<'PY'
import sys, tomllib
t = tomllib.load(open(sys.argv[1], "rb"))
assert t["wallpaper"]["path"] == sys.argv[2] and any(c["what"] == sys.argv[2] and c["author"] == "Zoé" for c in t["credits"]), t
PY
  $A delete cafe-dete-dore; test ! -e "$R/cafe-dete-dore"
  # undo takes back a new file whose name has spaces or accents
  printf '=== FILE: assets/my café notes.txt ===\nhi\n=== END FILE ===\n' > "$T/ans"
  bash extensions/ricing/rice take fcred "$T/ans" >/dev/null; test -f "$R/fcred/assets/my café notes.txt"
  bash extensions/ricing/rice take fcred --undo >/dev/null; test ! -e "$R/fcred/assets/my café notes.txt"
  # a rice.toml that cannot be read: every command says that, and undo still works
  printf '=== FILE: rice.toml ===\nid = "fcred\n=== END FILE ===\n' > "$T/ans"
  bash extensions/ricing/rice take fcred "$T/ans" >/dev/null 2>&1 || true
  printf 'id = "fcred\n' > "$R/fcred/rice.toml"
  bash extensions/ricing/rice list | grep fcred | grep -q "cannot be read"
  for c in check apply; do
    if bash extensions/ricing/rice $c fcred > "$T/broken" 2>&1; then echo "  ✗ rice $c took a broken rice.toml"; exit 1; fi
    grep -q "cannot be read" "$T/broken" || { cat "$T/broken"; exit 1; }
  done
  if grep -q Traceback "$T/broken"; then cat "$T/broken"; exit 1; fi
  $K bundle "$R/fcred" 2>&1 | grep -q 'id = "fcred'
  rm -rf "$R/fcred"
  # a wrong package name: the others are installed all the same, and it is told
  mkdir -p "$T/pstub"; printf '#!/bin/sh\n[ "$1" = -T ] && exit 127\nfor a; do [ "$a" = no-such-pkg ] && exit 1; done\nexit 0\n' > "$T/pstub/pacman"; chmod +x "$T/pstub/pacman"
  PATH="$T/pstub:$PATH" bash -c '
    warn() { echo "[!] $*"; }; pacman_install() { echo "installs: $*"; }
    eval "$(sed -n "/^rice_packages()/,/^}/p" box/desktop/look/look.sh)"
    rice_packages cmatrix no-such-pkg cava && exit 1; rice_packages cmatrix' > "$T/pkgs"
  grep -qx "installs: cmatrix cava" "$T/pkgs" && grep -q '^\[!\].*no-such-pkg' "$T/pkgs"
  bash extensions/ricing/rice new flike --like base >/dev/null
  python3 extensions/ricing/ricekit.py check "$R/flike" --draft >/dev/null || { python3 extensions/ricing/ricekit.py check "$R/flike" --draft; exit 1; }
  python3 extensions/ricing/ricekit.py full-write "$R/flike" "$T/fw" >/dev/null
  grep -q 'gaps_out = 14' "$T/fw/rice.lua" && grep -q 'pcall(require' "$T/fw/rice.lua" && grep -q '^color15 ' "$T/fw/kitty.conf"
  test "$(cat "$T/fw/frame.conf")" = "#0b1230 #d9dee9 #d7b46a"
  if command -v luac >/dev/null; then luac -p "$T/fw/rice.lua"; fi
  # settings of LARP Lite are refused
  cp -r "$R/fdemo" "$T/bad"; sed -i 's/^pacman = .*/apt = ["cmatrix"]/' "$T/bad/rice.toml"
  if python3 extensions/ricing/ricekit.py check "$T/bad" --draft >/dev/null; then echo "  ✗ apt accepted in a rice"; exit 1; fi
  printf 'hl.monitor({ output = "" })\n' > "$T/bad/assets/hypr/rice.lua"; sed -i 's/^apt = .*/pacman = []/' "$T/bad/rice.toml"
  if python3 extensions/ricing/ricekit.py check "$T/bad" --draft >/dev/null; then echo "  ✗ hl.monitor accepted in a rice"; exit 1; fi
  python3 extensions/ricing/ricekit.py bundle "$R/fdemo" | grep -q "for Nakaniwa: Hyprland"
  printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}' \
    '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' \
    '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"guide","arguments":{}}}' | python3 extensions/ricing/rice-mcp.py > "$T/mcpf.out"
  python3 - "$T/mcpf.out" <<'PY'
import json, sys
r = {m["id"]: m["result"] for m in map(json.loads, open(sys.argv[1]))}
names = {t["name"] for t in r[2]["tools"]}
assert r[1]["serverInfo"]["name"] == "nakaniwa" and "pacman" in names and not names & {"apt", "kit_update"}
assert "protected base" in r[3]["content"][0]["text"]
PY
)
[ $? = 0 ] || fail "Nakaniwa engine smoke test (rerun: bash -x tools/check.sh)"

# The Box alone (decision 0017, step 4): the default look applies with no extension installed,
# in a temporary HOME, from a copy of Nakaniwa without extensions/ (packages and Hyprland stubbed)
(
  set -e
  B="$T/box"; mkdir -p "$B/root/assets" "$B/stub" "$B/home"
  cp -r box "$B/root/" && cp -r assets/wallpapers "$B/root/assets/"
  for c in sudo pacman; do printf '#!/bin/sh\nexit 0\n' > "$B/stub/$c"; done
  printf '#!/bin/sh\nexit 1\n' > "$B/stub/hyprctl"   # no desktop running
  printf '#!/bin/sh\n[ "$1" = -u ] && { echo 1000; exit 0; }\nexec %s "$@"\n' "$(command -v id)" > "$B/stub/id"
  chmod +x "$B"/stub/*
  HOME="$B/home" NAKA_ROOT="$B/root" PATH="$B/stub:$PATH" bash box/desktop/look/naka-look.sh base > "$B/out" 2>&1 \
    || { cat "$B/out"; exit 1; }
  F="$B/home/.config/nakaniwa/full"
  test "$(cat "$B/home/.config/nakaniwa/current")" = base
  grep -q 'gaps_out = 14' "$F/rice.lua" && test "$(cat "$F/frame.conf")" = "#0b1230 #d9dee9 #d7b46a"
  grep -q '^waybar' "$F/session.list" && grep -q '^quickshell' "$F/session.list" && grep -q naka-jade-tide "$F/wallpaper.conf"
  test -f "$B/home/.config/gtk-4.0/gtk.css"
  # nothing in box/ reaches into extensions/ but look.sh's guarded [[download]] (rices only)
  bad=$(grep -rn 'extensions/' box --include='*.sh' --include='*.lua' --include='*.qml' --include='*.py' \
        | grep -v '^[^:]*:[0-9]*: *#' | grep -v '^box/desktop/look/look.sh:[0-9]*:RICEKIT=' || true)
  [ -z "$bad" ] || { echo "  ✗ box/ uses the Ricing extension:"; echo "$bad"; exit 1; }
)
[ $? = 0 ] || fail "Box without extensions smoke test (rerun: bash -x tools/check.sh)"

# An instance made by LARP, converted (box/linux/from-larp.sh, decision 0024), in a temporary HOME
F=$(mktemp -d)
(
  set -e
  export HOME="$F" NAKA_TEST=1
  mkdir -p "$F"/.local/{bin,lib/larp,share/{wsl-desktop/{box,assets/wallpapers},applications}} "$F"/.config/{wsl-desktop/{full,rices/mine},ghostty} "$F"/.cache/wsl-desktop "$F/Pictures"
  echo mine > "$F/.config/wsl-desktop/current"; echo 'cmd = "larp-run files"' > "$F/.config/wsl-desktop/rices/mine/rice.toml"
  printf 'WP=%s\n' "$F/.local/share/wsl-desktop/assets/wallpapers/larp-tide.jpg" > "$F/.config/wsl-desktop/full/wallpaper.conf"
  printf 'larp-make-rice\nfirefox\n' > "$F/.config/wsl-desktop/full/dock-pins"
  echo 'monitor=LARP-1' > "$F/.config/wsl-desktop/full/user.conf"
  printf -- '-- mine\n-- larp-settings: begin\n_G.larp_animations = false\n-- larp-settings: end\n' > "$F/.config/wsl-desktop/full/settings.lua"
  echo '. "$HOME/.config/wsl-desktop/shell.sh"' > "$F/.bashrc"
  echo 'export LARP_NO_GREETING=1; alias m=~/.local/bin/larp-of-mine' >> "$F/.bashrc"
  touch "$F/.local/share/wsl-desktop/assets/wallpapers/larp-tide.jpg" "$F/.local/lib/larp/hyprbars.so"
  A="$F/.local/share/applications"; printf '[Desktop Entry]\nX-LARP-Kept=true\nExec=%s/.local/bin/larp-terminal\n' "$F" > "$A/a.desktop"
  touch "$F"/.local/bin/{larp-menu,larp-of-mine} "$A"/{larp-settings,larp-of-mine}.desktop "$F/Pictures/larp.jpg"
  # A LARP put back by naka restore opens with its own session.sh, with the window's options
  echo 'echo "larp $*"' | install -D /dev/stdin "$F/.local/share/wsl-desktop/box/linux/session.sh"
  test "$(bash box/linux/session.sh --full --port 50600)" = "larp --full --port 50600"
  bash box/linux/from-larp.sh >/dev/null
  # An update that stops here leaves a LARP that opens as it was: its programs go, and its settings
  # change, once the new ones are there
  test ! -L "$F/.local/bin/larp-menu" && test -f "$A/larp-settings.desktop" && test -f "$F/.local/lib/larp/hyprbars.so"
  ( . "$F/.config/wsl-desktop/full/wallpaper.conf" && test -f "$WP" ) && test -f "$F/Pictures/larp.jpg"
  grep -qx larp-make-rice "$F/.config/wsl-desktop/full/dock-pins" && grep -q '/larp-terminal$' "$A/a.desktop"
  W="$F/.local/share/nakaniwa"; mkdir -p "$W/assets"; cp -r box "$W/"; cp -r assets/wallpapers "$W/assets/"
  touch "$F/.local/bin/naka-menu" "$A/naka-settings.desktop"
  bash box/linux/from-larp.sh --links; bash box/linux/from-larp.sh --links; bash box/linux/from-larp.sh >/dev/null   # again: nothing more
  test ! -e "$A/larp-settings.desktop" && test -f "$A/larp-of-mine.desktop"
  grep -qx 'export NAKA_NO_GREETING=1 LARP_NO_GREETING=1; alias m=~/.local/bin/larp-of-mine' "$F/.bashrc"
  C="$F/.config/nakaniwa"
  test "$(cat "$C/current")" = mine && test "$(cat "$F/.config/wsl-desktop/current")" = mine
  grep -q 'larp-run files' "$C/rices/mine/rice.toml"      # a rice is its author's: not edited
  grep -q '/nakaniwa/assets/wallpapers/naka-tide.jpg' "$C/full/wallpaper.conf"
  grep -qx naka-make-rice "$C/full/dock-pins" && grep -qx firefox "$C/full/dock-pins"
  grep -q '^-- naka-settings: begin' "$C/full/settings.lua" && grep -q '_G.naka_animations' "$C/full/settings.lua"
  grep -q nakaniwa/shell.sh "$F/.bashrc" && grep -qx X-Nakaniwa-Kept=true "$A/a.desktop" && grep -q '/naka-terminal$' "$A/a.desktop"
  test "$(readlink "$F/.local/bin/larp-menu")" = naka-menu && test -f "$F/.local/bin/larp-of-mine" && test -e "$F/Pictures/nakaniwa.jpg"
  grep -qx 'monitor=NAKA-1' "$C/full/user.conf" && test -d "$F/.local/lib/nakaniwa" && test ! -e "$F/.local/lib/larp"
  test -f "$W/box/desktop/icons/larp-mark.svg" && test -f "$W/assets/wallpapers/larp-jade-tide.jpg"
  [ -z "$(find "$F" -xtype l)" ]                           # no broken link
  # A rice of 2.6.0: its larp-notify is naka-notify for Settings and the shortcuts, as long as it is the look
  R="$C/rices/mine"; mkdir -p "$R"
  printf 'id = "mine"\nname = "Mine"\nversion = "0.1.0"\nauthor = "me"\nengine = "full"\n' > "$R/rice.toml"
  printf '%s\n' 'install -m 755 /bin/true "$BIN/larp-notify"; managed "$BIN/larp-notify"' > "$R/apply.sh"
  PATH="$T/box/stub:$PATH" NAKA_ROOT="$W" bash -c '. "$NAKA_ROOT/box/desktop/look/look.sh"; apply_full "$1"' _ "$R" > "$T/oldrice" 2>&1 \
    || { cat "$T/oldrice"; exit 1; }
  test "$(readlink "$F/.local/bin/naka-notify")" = larp-notify && test ! -e "$F/.local/bin/naka-of-mine"
)
[ $? = 0 ] || fail "conversion of a LARP instance (box/linux/from-larp.sh; rerun: bash -x tools/check.sh)"
rm -rf "$F"

# Windows' Start menu (box/linux/start-menu.py): apps hidden from WSLg and kept in Nakaniwa, then back as they were
(
  set -e
  M="$T/menu"; mkdir -p "$M/sys" "$M/own"
  export NAKA_APPS="$M/sys" NAKA_OWN_APPS="$M/own" NAKA_START_MENU="$M/choice"
  printf '[Desktop Entry]\nType=Application\nName=One\nExec=one\n\n[Desktop Action new]\nName=New\nExec=one -n\n' > "$M/sys/one.desktop"
  printf '[Desktop Entry]\nType=Application\nName=Two\nNoDisplay=false\nExec=two' > "$M/sys/two.desktop"   # no end of line
  printf '[Desktop Entry]\nType=Application\nName=Term\nExec=term\nTerminal=true\n' > "$M/sys/term.desktop"
  printf '[Desktop Entry]\nType=Application\nName=Mine\nExec=mine\n' > "$M/sys/mine.desktop"
  printf '[Desktop Entry]\nName=My own\n' > "$M/own/mine.desktop"
  sums() { (cd "$M/sys" && sha256sum *.desktop); }   # no diff in Nakaniwa's instance
  before=$(sums); S="python3 box/linux/start-menu.py"
  $S sync | grep -q "hide (3 apps only in Nakaniwa, 0 in"
  $S sync | grep -q "hide (3 apps only in Nakaniwa, 0 in"      # twice: nothing more
  test "$(grep -c '^NoDisplay=true' "$M/sys/one.desktop")" = 1
  # the line is in the main group, not in the actions; the copy Nakaniwa reads has none
  sed '/^\[Desktop Action/q' "$M/sys/one.desktop" | grep -q '^NoDisplay=true'
  ! grep -q '^NoDisplay=true' "$M/own/one.desktop" && test ! -e "$M/own/term.desktop"   # a terminal app: WSLg leaves it out by itself
  grep -q '^Name=My own' "$M/own/mine.desktop"
  mv "$M/sys/two.desktop" "$M/two"; $S sync >/dev/null; test ! -e "$M/own/two.desktop"   # package removed
  mv "$M/two" "$M/sys/two.desktop"
  $S show | grep -q "show (0 apps only in Nakaniwa, 3 in"; $S sync | grep -q "show (0"        # the choice is kept
  test "$(sums)" = "$before" && test "$(ls "$M/own" | grep -c 'desktop$')" = 1
)
[ $? = 0 ] || fail "Start menu smoke test (rerun: bash -x tools/check.sh)"


# Extension contract v0 (decision 0017 § 6): every manifest is valid, and each extension installs,
# passes its check.sh and removes cleanly (nothing it provides left) in a temporary HOME
(
  set -e
  E="$T/ext"; mkdir -p "$E/home/.config/nakaniwa"
  export HOME="$E/home" NAKA_ROOT="$PWD" NAKA_DISTRO=arch; unset NAKA_EXTENSIONS
  X="python3 box/linux/naka-ext.py"
  $X list > "$E/list" 2>&1 || { cat "$E/list"; exit 1; }
  for d in extensions/*/; do
    n=$(basename "$d"); grep -q "^  $n " "$E/list" || { echo "  ✗ $n: no valid extension.toml"; cat "$E/list"; exit 1; }
    $X install "$n" > "$E/out" 2>&1 || { cat "$E/out"; exit 1; }
    grep -qx "$n" "$HOME/.config/nakaniwa/extensions"
    $X check "$n" > "$E/out" 2>&1 || { cat "$E/out"; exit 1; }
    $X remove "$n" > "$E/out" 2>&1 || { cat "$E/out"; exit 1; }
    ! grep -qx "$n" "$HOME/.config/nakaniwa/extensions"
  done
  test ! -e "$HOME/.local/bin/rice"
  # sync: a fresh instance gets the default ones, a removal is kept, NAKA_EXTENSIONS="" empties
  rm "$HOME/.config/nakaniwa/extensions"
  $X sync --fresh >/dev/null && test -L "$HOME/.local/bin/rice"
  $X remove ricing >/dev/null && $X sync >/dev/null && test ! -e "$HOME/.local/bin/rice"
  $X install ricing >/dev/null && NAKA_EXTENSIONS="" $X sync >/dev/null && test ! -e "$HOME/.local/bin/rice"
  # an instance from before the state file: what is in place counts as installed
  $X install ricing >/dev/null; rm "$HOME/.config/nakaniwa/extensions"
  $X list > "$E/list"; grep -q '^  ricing .* installed' "$E/list"
  # refusals: a distro it is not made for, a manifest from another contract
  $X remove ricing >/dev/null
  if NAKA_DISTRO=ubuntu $X install ricing >/dev/null 2>&1; then
    echo "  ✗ ricing installed on a distro it does not support"; exit 1
  fi
  mkdir -p "$E/exts"; cp -r extensions/ricing "$E/exts/"; sed -i 's/^contract = 0/contract = 9/' "$E/exts/ricing/extension.toml"
  NAKA_EXT_DIR="$E/exts" $X list > "$E/list" 2>&1 || true
  if grep -q '^  ricing ' "$E/list"; then echo "  ✗ a manifest of another contract accepted"; exit 1; fi
)
[ $? = 0 ] || fail "extension contract smoke test (rerun: bash -x tools/check.sh)"

[ "$ok" = 1 ] && echo "All checks passed." || { echo "Checks FAILED."; exit 1; }

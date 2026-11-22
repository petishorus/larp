#!/usr/bin/env bash
# Pre-commit checks: shell syntax, PowerShell encoding (exactly one UTF-8 BOM, CRLF), rices, README gallery.
set -u; cd "$(dirname "$0")/.."; ok=1
for f in linux/*.sh linux/rice linux/base/*.sh linux/components/*.sh rices/*/apply.sh rices/*/*.sh; do bash -n "$f" || { echo "syntax: $f"; ok=0; }; done
for f in windows/*.ps1; do
  python3 - "$f" <<'PY' || ok=0
import sys; b=open(sys.argv[1],'rb').read()
if not b.startswith(b'\xef\xbb\xbf') or b[3:].startswith(b'\xef\xbb\xbf'): print("BOM:", sys.argv[1]); sys.exit(1)
if b'\n' in b.replace(b'\r\n', b''): print("line endings (need CRLF):", sys.argv[1]); sys.exit(1)
PY
done
python3 linux/ricekit.py check $(ls -d rices/*/ | grep -v '/_') >/dev/null || { python3 linux/ricekit.py check $(ls -d rices/*/ | grep -v '/_'); ok=0; }
python3 linux/ricekit.py gallery --check >/dev/null || { echo "README gallery out of date: python3 linux/ricekit.py gallery"; ok=0; }
[ "$ok" = 1 ] && echo "All checks passed." || { echo "Checks FAILED."; exit 1; }

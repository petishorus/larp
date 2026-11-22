#!/usr/bin/env bash
# WSL Desktop — WSLg transport: share the clipboard (text) between the desktop (Xephyr display,
# its own clipboard) and Windows.
#   desktop -> Windows : through WSLg's display, which WSLg syncs with Windows
#   Windows -> desktop : read from Windows itself (a small PowerShell watcher), because WSLg
#                        sometimes announces the Windows text but hands over an empty one;
#                        WSLg's display stays the fallback when PowerShell is not reachable.
# Usage: clipboard-sync.sh <desktop display> <wslg display>
IN="$1"; OUT="$2"
get() { timeout 1 xclip -display "$1" -selection clipboard -o -t UTF8_STRING 2>/dev/null 9>&-; }
put() { printf '%s' "$2" | xclip -display "$1" -selection clipboard -i >/dev/null 2>&1 9>&-; }   # 9>&-: the xclip that stays to serve the text must not keep the lock
# Only one copy per desktop display (a restarted session must not stack them)
exec 9>"/tmp/wsld-clipboard-${IN#:}.lock"; flock -n 9 || exit 0
# Wait for the desktop's X server: its socket appears before it accepts connections
for _ in $(seq 100); do xset -display "$IN" q >/dev/null 2>&1 && break; sleep 0.2; done

# Windows clipboard watcher: prints the text (base64, one line) each time it changes
PS=/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe
WIN_FD=""
if [ -x "$PS" ]; then
  coproc WINCLIP { exec 9>&-; "$PS" -NoProfile -NonInteractive -Command '
    # Never hold the clipboard: watch its change counter (no access), and read the text only
    # once after a change, so other apps (screenshot tool…) always find it free.
    Add-Type -Namespace Wsld -Name Clip -MemberDefinition '\''[DllImport("user32.dll")] public static extern uint GetClipboardSequenceNumber();'\''
    $n = [Wsld.Clip]::GetClipboardSequenceNumber(); $l = $null; $first = $true
    while ($true) {
      $s = [Wsld.Clip]::GetClipboardSequenceNumber()
      if ($first -or $s -ne $n) {
        $n = $s; $first = $false
        Start-Sleep -Milliseconds 250
        try { $t = Get-Clipboard -Raw -ErrorAction Stop } catch { $t = $null }
        if ($t -ne $null -and $t -ne $l) {
          $l = $t
          [Console]::Out.WriteLine([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($t)))
          [Console]::Out.Flush()
        }
      }
      Start-Sleep -Milliseconds 400
    }' 2>/dev/null; }
  WIN_FD=${WINCLIP[0]}
  trap 'kill "$WINCLIP_PID" 2>/dev/null' EXIT
fi

last=""; fails=0
while :; do
  # Stop only when the display is really gone (5 failed checks in a row), not on a hiccup
  if ! xset -display "$IN" q >/dev/null 2>&1; then
    fails=$((fails + 1)); [ "$fails" -ge 5 ] && exit 0; sleep 1; continue
  fi
  fails=0
  a=$(get "$IN")
  # Windows -> desktop, from the watcher (latest change only)
  w=""; got=0
  if [ -n "$WIN_FD" ]; then
    while IFS= read -r -t 0.05 -u "$WIN_FD" line; do w=$line; got=1; done
  fi
  if [ "$got" = 1 ]; then
    t=$(printf '%s' "$w" | base64 -d 2>/dev/null | tr -d '\r')
    if [ -n "$t" ] && [ "$t" != "$a" ] && [ "$t" != "$last" ]; then last=$t; put "$IN" "$t"; sleep 0.4; continue; fi
  fi
  b=$(get "$OUT")
  if [ -n "$a" ] && [ "$a" != "$last" ] && [ "$a" != "$b" ]; then last=$a; put "$OUT" "$a"
  elif [ -z "$WIN_FD" ] && [ -n "$b" ] && [ "$b" != "$last" ] && [ "$b" != "$a" ]; then last=$b; put "$IN" "$b"
  fi
  sleep 0.4
done

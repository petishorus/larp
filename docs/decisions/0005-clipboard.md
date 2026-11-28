# 0005 — Clipboard: read Windows directly, watch its change counter

**Status:** accepted (1.3.1 → 1.3.3, 2026-11-22)

## Context

Copy and paste between Windows and the desktop (which is a nested X server, not a WSLg window)
needs a sync. Real problems met:

1. The sync sometimes started before the desktop accepted connections and quit; two instances
   could run at once.
2. WSLg announced Windows text but handed over an **empty** `UTF8_STRING`: pasting from Windows
   failed.
3. A first fix polled the Windows clipboard several times a second, which **blocked the Windows
   Snipping Tool** (and other apps opening the clipboard).

## Decision

- `linux/clipboard-sync.sh`: one instance per display (`flock`), waits for the desktop, survives
  hiccups, restarted with every session.
- **Windows → desktop**: a small PowerShell watcher reads `GetClipboardSequenceNumber` (needs no
  clipboard access) and reads the text **only when it changed**.
- **Desktop → Windows**: through WSLg, which works in that direction.

## Consequences

- Reliable copy and paste both ways; the Windows clipboard is opened once per change only.

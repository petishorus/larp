---
name: vm-check
description: See the LARP Full desktop as it is now - check the VM chain, list windows and daemons, take a screenshot and look at it, read the logs. Use before and after changing anything on LARP Full, or when the owner reports a problem on the VM.
---

# Look at the LARP Full VM

1. `bash legacy/vm/vm doctor` — if a line says NO, follow its hint (or tell the owner what to do:
   open the LARP Full window, run `dev-vm.sh` once, run `connect-claude.ps1`).
2. `bash legacy/vm/vm state` — windows, desktops, monitors, plugins (hyprbars), LARP daemons.
3. `bash legacy/vm/vm shot` and read `legacy/vm/.probe/screen.png` with the image reader.
   Name shots by step (`bash legacy/vm/vm shot before-fix`) to compare.
4. `bash legacy/vm/vm logs` — Hyprland errors (Lua errors show there), `edges.log`, rice log.
5. Report what you see in French, briefly; point out anything broken or off-theme
   ("Jade & Tide": navy #0b1230, jade #5dbba6, tide blue #4a8fe7 / #4cc6ee, gold #d7b46a).

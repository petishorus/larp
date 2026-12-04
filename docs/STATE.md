# State — latest session notes

Short notes for the next session (Claude Code or a chat): what was just done, what is half done,
what to check first. Replace them at the end of each session (`/session-end`); the long-term
plan is `ROADMAP.md`.

## 2026-12-03 — Hyprland on the GPU in WSL: study + own viewer prototype

Done (published on `main`, branch `wsl-gpu` merged):
- Study `docs/wsl-gpu/feasibility.md`: Hyprland 0.53 renders on the GPU (d3d12) headless in WSL
  with a 2-change aquamarine patch; no kernel work, no `vkms`.
- Viewer prototype `docs/wsl-gpu/viewer.md`, code `tools/wsl-gpu/`: `larp-stream` (Linux,
  screencopy → diff → LZ4 → vsock) + `LarpView.exe` (Windows, C#, raw D3D11, keyboard hook).
  Measured by `LarpView.exe --bench`: 115 images/s at 120 Hz, key → screen median 22.8 ms,
  idle 0 % CPU; wayvnc on the same Hyprland: ~50 updates/s, 42–48 ms (the study's 17 ms with VNC
  could not be reproduced). AZERTY verified with keys injected through the protocol.
- Everything was tested only in the throwaway instance `Hypr-Test` (Hyprland still running there,
  with `dxg-dmabuf-shim.so` preloaded).

To check first (not yet confirmed by the owner):
- The real keyboard and mouse (the benches bypass the Windows hook):
  `& "$env:LOCALAPPDATA\Programs\LARP\LarpView.exe"`, then AltGr (`@ # €`), dead keys (`^` + `e`),
  Super+Return, Super+`&é"`, wheel, Super+drag, window resize. Log: `%LOCALAPPDATA%\LARP\wslview.log`.

Next:
- The owner discusses in the LARP Project of Claude Desktop whether this path goes on (Hyprland
  mode in LARP Lite, or instead of the LARP Full VM); its summary becomes a record in
  `docs/decisions/` (would revisit 0008/0009).
- Otherwise: "Rices on LARP Full" in `ROADMAP.md`. Still unconfirmed from 2026-12-01: window drop
  on screen edges (`larp-edges`, 32 px zones) and the Ghostty cursor trail.

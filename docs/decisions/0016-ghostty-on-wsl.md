# 0016 — Ghostty on WSL: GTK draws with cairo, no moving shader; foot dressed as a fallback

**Status:** proposed (2026-12-05)

## Context

The owner's goal for LARP on WSL ([0015](0015-larp-on-wsl.md)): nobody should be able to tell it
from a native Arch, and the terminal must stay as beautiful as possible. The audit
([native-audit.md](../wsl-gpu/native-audit.md)) measured Ghostty, the base rice's terminal, at
38–47 ms from key to screen, against ~15 ms for foot (CPU-drawn) and ~10–15 ms natively.

In WSL, Mesa d3d12 cannot hand GPU buffers to Hyprland. Ghostty 1.4 then reads each frame back
and gives GTK a memory texture; GTK's GL renderer uploads it again and Mesa reads the window back
once more for Hyprland. The rice's shaders also kept Ghostty's animation loop running while it
had the focus: every frame went through those copies, 113 % of a core with nothing on screen
changing.

## Decision

1. **On WSL, GTK 4 programs draw with cairo** (`GSK_RENDERER=cairo`, set by `hyprland.lua` when
   Mesa runs on d3d12): two whole-window copies less per frame, Ghostty ~32 ms instead of ~40,
   with the same look. Only Ghostty uses GTK 4 in LARP today. The VM keeps GTK's default.
2. **On WSL, the base rice keeps Ghostty's glow but not the cursor trail**, with
   `custom-shader-animation = false`: Ghostty draws only when the text changes (2 % CPU idle).
   The trail needs the animation loop; frozen, it would stay on screen. The VM keeps both.
3. **foot is dressed like the rice's Ghostty** (`[terminal]` of the rice, plus
   `assets/foot/foot.ini`), but **Ghostty stays the default terminal** until the owner chooses:
   foot reaches ~15 ms, has no ligatures and no glow.

## Consequences

- A rice for LARP should not rely on an animated Ghostty shader on WSL (`docs/DEVELOPING.md`).
- The rest of Ghostty's gap (its own read-back, Hyprland's upload) would need a patched Ghostty
  drawing into shareable GBM buffers and handing them to Hyprland as a subsurface: not started.
- If GTK 4 apps other than Ghostty arrive, check that cairo suits them (it should: on WSL their
  windows reach Hyprland through the CPU anyway).

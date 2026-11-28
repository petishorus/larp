# Hyprland in WSL — probes

The four tests behind [docs/decisions/0008-hyprland-on-wsl.md](../../docs/decisions/0008-hyprland-on-wsl.md).
Run them **only in a throwaway Ubuntu 26.04 WSL instance** (they install packages and add your
user to the `video` and `render` groups):

```powershell
wsl --install Ubuntu-26.04 --name Hypr-Test      # then, inside it, from the repository folder:
```
```bash
bash tools/hyprland/probe1.sh    # versions, devices, renderer, Hyprland nested in WSLg
bash tools/hyprland/probe2.sh    # groups (run twice), DRM drivers, GL/EGL/Vulkan, 5 Hyprland variants
bash tools/hyprland/probe3.sh    # Hyprland nested in Weston (software and d3d12)
bash tools/hyprland/probe4.sh    # full Hyprland log, vkms, Weston backends, Mesa drivers
```

Results of 2026-11-28 are in the decision record. Re-run `probe4.sh` when WSL or WSLg changes: if
WSLg ever offers `zwp_linux_dmabuf_v1` with a render device and `wl_compositor` v6, Hyprland may
start. Remove the instance afterwards: `wsl --unregister Hypr-Test`.

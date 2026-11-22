# Changelog

## 1.0.0 — unreleased

First version.

- **Default look, macOS-like**: dark WhiteSur theme, slim top bar, centered Plank dock with zoom, window buttons on the left, rounded corners and shadows (picom), custom wallpaper.
- **Desktop**: XFCE in WSL (Ubuntu 24.04), opened from Windows through xrdp (port 3390) in a window, without a login screen.
- **One-command install** (`windows/install.ps1`): WSL, Ubuntu, systemd, Linux user, desktop, "WSL Desktop" icon, automatic login. Scaling and window size detected from Windows.
- **Dedicated instance**: installs into its own `WSL-Desktop` distro; personal distros are never reused or modified without explicit consent.
- **Re-runnable / updates**: the installer detects and keeps what exists (distro, previous install, active rice, window size, saved login). `update.ps1` pulls and reinstalls; `-Quick` skips packages for fast testing; installed version is recorded.
- **Launcher** that keeps WSL running during the session and releases it on close.
- **Rice system**: `rice` command (`list`, `apply`, `reset`, `current`, `new`), commented template, managed files cleaned up when switching rices.
- **Example rice `hacker`**: Tokyonight Green/Black, Kali-style bar, neon glow, Kali-style prompt, fastfetch, rotating matrix wallpapers.
- **Fixes built in**: black screen caused by WSLg (session forced to X11), unused GNOME services disabled, `Alt` shortcuts (usable in windowed mode).

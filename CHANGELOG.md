# Changelog

## 1.0.0 — unreleased

First version.

- **Default look, macOS-like**: dark WhiteSur theme, slim top bar, centered Plank dock with zoom, window buttons on the left, rounded corners and shadows (picom), custom wallpaper.
- **Desktop**: XFCE in WSL (Ubuntu 24.04), opened from Windows through xrdp (port 3390) in a window, without a login screen.
- **One-command install** (`windows/install.ps1`): WSL, Ubuntu, systemd, Linux user, desktop, "WSL Desktop" icon, automatic login. Scaling and window size detected from Windows.
- **Dedicated instance**: installs into its own `WSL-Desktop` distro; personal distros are never reused or modified without explicit consent.
- **Re-runnable / updates**: the installer detects and keeps what exists (distro, previous install, active rice, window size, saved login). `update.ps1` pulls and reinstalls; `-Quick` skips packages for fast testing; installed version is recorded.
- **Native-looking launcher**: window titled "WSL Desktop" with its own icon, keeps WSL running during the session and releases it on close; reopens the desktop automatically after a rice is applied from inside it.
- **Window / full screen**: `Ctrl`+`Alt`+`F` inside the desktop reconnects in the other mode at the right size (session kept); default chosen with `-Fullscreen` / `-Windowed`, plus Start menu entries.
- **Windows browser integration**: links open in the default Windows browser (`wslview`).
- **Rice system**: `rice` command (`list`, `apply`, `reset`, `current`, `new`, `log`), commented template, managed files cleaned up when switching rices; a rice can also pick its own window manager (`set_session`).
- **Example rice `hacker`**: Tokyonight Green/Black, Kali-style bar, neon glow, Kali-style prompt, fastfetch, rotating matrix wallpapers.
- **Reliability**: interrupted package installs repaired automatically, install stops on package errors, CI checks (shell syntax, ShellCheck, config generation, PowerShell 5.1 parsing) on every push, `tools/check.sh` before committing.
- **Fixes built in**: black screen caused by WSLg (session forced to X11), unused GNOME services disabled, `Alt` shortcuts (usable in windowed mode).

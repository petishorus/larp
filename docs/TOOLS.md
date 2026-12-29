# Ricing tools for Nakaniwa (Arch on WSL)

Everything you can use to change the look of Nakaniwa, the Hyprland desktop that runs in its Arch WSL
instance (`Nakaniwa-Arch` for a new install; `naka list` shows its name): what is already installed,
what one line of a rice can add, and what does not work on WSL.

## Why Nakaniwa

"Ricing" is the Linux habit of dressing a desktop until it looks like no one else's: the window
manager, the bar, the menus, the colors, the fonts, the terminal, the wallpaper. It is fun and it is
how many people learn Linux, but it usually starts with a weekend of installing Arch on a spare
disk, and a broken config means a black screen.

Nakaniwa (a Linux garden inside Windows) removes that first step. On Windows, one click on the
**Nakaniwa** icon opens a real Arch Linux with Hyprland in a window, in about five seconds, with
nothing to install but WSL. It already looks finished (the base look, "Jade & Tide"), so you can
use it every day, and every part of it can be changed:

- a whole look is a **rice**: one folder with a `rice.toml` and its files, that `rice apply` puts
  on the desktop and `rice reset` takes off again. Nothing you try can break the desktop for good;
- `rice dev` shows every saved change at once, so you can rice with the window open beside your
  editor, or let an AI assistant make the changes while you look;
- rices are plain text, small and checked (`rice check`), so they can be shared on GitHub and
  applied by anyone.

This page is the toolbox: what each tool does and whether you can use it here.

## How to read the tables

| State | Meaning |
|---|---|
| **Installed** | present in the instance today, put there by the setup (`distros/arch/setup-wsl.sh`) or by the base rice. A rice can count on the setup's tools; the base rice's are there only while it (or a rice copied from it) is applied |
| **Component** | Nakaniwa has a component for it (`box/desktop/look/components/`): `requires = ["<name>"]` in `rice.toml` installs it, links `assets/<name>/` as its config and starts it with the desktop |
| **Available** | in the official Arch repositories at Nakaniwa's pinned date: add it to `[packages] pacman = [...]` of your rice; start a program that keeps running with `autostart` in the rice's `apply.sh` |
| **AUR / source** | not in the official repositories. A rice cannot install it today (`[packages]` takes no AUR); you can build it yourself in the instance (`sudo pacman -S base-devel git`, then `makepkg`), but your rice will then not work for others |
| **Not on WSL** | needs something WSL does not give (a real screen, a backlight, a boot, Bluetooth…) or costs too much here |

Checked in `LARP-Full-WSL` on 2026-12-05 (Hyprland 0.57.2, packages of the Arch Linux Archive of
2026/12/03, base rice "Jade & Tide" applied). To check again, see [the end of this page](#keeping-this-page-true).

## The compositor and Hyprland's own tools

| Tool | Role | State | Why it matters |
|---|---|---|---|
| Hyprland 0.57.2 | the compositor: windows, workspaces, borders, rounding, blur, shadows, animations | Installed | The heart of every rice: `[hyprland]` in `rice.toml` and `assets/hypr/*.lua` change it live, blur and animations included |
| hyprbars (plugin) | title bars on windows (hide, maximize, close) | Installed (built by `naka-plugins`) | Gives Nakaniwa its Windows-like windows; colors come from the rice's `[window]` |
| Other official plugins (hyprexpo, hyprtrails, hyprwinwrap, borders-plus-plus, hyprfocus…) | overview of workspaces, window trails, a window as wallpaper, double borders | AUR / source | Same source as hyprbars, but `naka-plugins` builds only hyprbars today: wiring one in is a change to Nakaniwa, not to a rice |
| hyprpaper | wallpaper daemon | Available (out of the base since 2026-12-05) | Nakaniwa sets wallpapers with swaybg (`set_wallpaper`, `[wallpaper]`); a rice that wants hyprpaper lists it in `[packages]` |
| hyprpicker | color picker on screen | Installed | Pick a color from any window for your palette (control center, or `hyprpicker -a`) |
| hyprshot | screenshots of a window, zone or screen | Installed | Print / Shift+Print use grim + slurp; hyprshot is a friendlier alternative |
| hyprcursor | cursor theme format of Hyprland | Installed | Sharp cursors at any scale, if the cursor theme ships in that format |
| hyprpolkitagent | password prompts for admin actions | Installed | Makes GUI apps that ask for rights work; nothing to style |
| hyprland-guiutils | Hyprland's small dialogs | Installed | Used by Hyprland itself |
| hyprlock | lock screen | Installed, little use | Works, but Windows already locks your session; only worth it as a show-off screen |
| hypridle | runs commands when idle | Available | Could dim or lock after a delay; same remark as hyprlock |
| hyprsunset | night light (warmer colors) | Available, **no visible effect on WSL** (out of the base since 2026-12-05) | Its color change happens at the monitor's output, which the Nakaniwa window never sees. Nakaniwa's night light (quick settings, Settings › Displays) is a warm veil on the overlay layer instead (a screen shader is not seen either) |
| xdg-desktop-portal-hyprland | file pickers, screen sharing for apps | Installed | Needed by apps that ask "share your screen" or open file dialogs |

## Bars, shells and widgets

| Tool | Role | State | Why it matters |
|---|---|---|---|
| Waybar | status bar (JSON config + CSS) | Installed, Component `waybar` | The easiest bar to style: CSS only. Jade & Tide's bar is a full example |
| Quickshell | build bars, docks, dashboards and launchers in QML | Installed, Component `quickshell` | The most powerful option: anything you can draw. Jade & Tide's control center uses it |
| eww | widgets in its own language (yuck) + SCSS | Component `eww` (built from source on first use, ~5 min) | Great for dashboards and desktop widgets |
| nwg-panel | panel with a GUI to configure it | Available | A bar you configure with clicks instead of files |
| nwg-dock-hyprland | macOS-like dock | Available | A dock under the windows, styled with CSS |
| nwg-drawer | full-screen app grid | Available | A launcher like a phone's app drawer |
| ironbar | bar in GTK, CSS styled | Available | An alternative to Waybar with popups built in |
| AGS / Astal, HyprPanel | widget toolkits in TypeScript / ready-made panel | AUR / source | Popular in rices you will find online; not installable by a rice today |

## Launchers and menus

| Tool | Role | State | Why it matters |
|---|---|---|---|
| rofi 2.1 (Wayland built in) | launcher, window switcher, menus | Installed, Component `rofi` | Alt+F2 / Super+R and the Nakaniwa menu; themed with `.rasi` files. The old `rofi-wayland` is now plain `rofi` |
| rofi-calc, rofi-emoji | calculator and emoji modes for rofi | Installed (base rice) | Ctrl+Tab in the launcher (Alt+F2) |
| wofi | GTK launcher | Component `wofi` (out of the base since 2026-12-05) | Simple, CSS styled; `requires = ["wofi"]` installs it |
| fuzzel | fast launcher | Available, Component `fuzzel` | Minimal and quick, an ini file to style it |
| bemenu | dmenu-like menu | Available | For script menus in the dmenu style |
| tofi, walker, anyrun | launchers | AUR / source | Seen in many rices; not installable by a rice today |
| wlogout / wleave | power menu | AUR / source | The base already has `naka-menu power`, which a rice can restyle |
| nwg-bar | power menu with icons | Available | An installable alternative to wlogout |

## Notifications and on-screen displays

| Tool | Role | State | Why it matters |
|---|---|---|---|
| mako | notification popups | Installed, Component `mako` | Light; Jade & Tide's do-not-disturb uses it (`naka-notify`). Use one daemon only |
| SwayNotificationCenter (swaync) | popups + a notification center panel | Available, Component `swaync` | Notification history and quick toggles in one panel |
| dunst | notification popups | Available, Component `dunst` | The classic one |
| fnott | notification popups | Available | Another light daemon |
| SwayOSD | volume / brightness pop-ups | Available | Nice volume feedback; brightness does nothing on WSL |
| libnotify (`notify-send`) | send a notification from a script | Installed | For your own scripts and widgets |

## Wallpapers

| Tool | Role | State | Why it matters |
|---|---|---|---|
| swaybg | still wallpaper | Installed | What Nakaniwa uses: `[wallpaper]` in `rice.toml`, a folder rotates |
| awww (formerly swww) | wallpaper with animated transitions, GIFs | Available | Pretty transitions; each animated frame costs a copy on WSL, so keep them short |
| wpaperd | wallpaper per workspace with transitions | Available | Rotation with fades |
| mpvpaper, waypaper | video wallpaper / wallpaper picker GUI | AUR / source | A video wallpaper redraws the whole screen all the time: heavy on WSL |
| ImageMagick, python-pillow | edit, crop, blur, tint images | Available | Make wallpaper variants (blurred lock screen, tinted to the palette) in `apply.sh` |

## Terminals and the shell

| Tool | Role | State | Why it matters |
|---|---|---|---|
| Ghostty 1.4 | terminal, GPU shaders, native tabs | Installed (default) | The base terminal; glow shader yes, **animated shaders no** on WSL ([0016](decisions/0016-ghostty-on-wsl.md)) |
| foot | fast CPU terminal | Installed | ~15 ms from key to screen, dressed like Ghostty; no ligatures, no shaders |
| kitty | GPU terminal, images in the terminal | Available (out of the base since 2026-12-05) | Styled by `[terminal]` too; add `"kitty"` to `[packages]` (and `terminal = "kitty"`) |
| Alacritty, WezTerm | terminals | Available | Not styled by `[terminal]` yet: the rice must ship their config |
| starship | prompt | Installed | One TOML file for a beautiful prompt in every shell |
| fastfetch | system info banner with logo | Installed | The screenshot classic; its logo and colors are a rice file |
| btop | resource monitor in the terminal | Available (out of the base since 2026-12-05: Resources) | Themeable (Jade & Tide theme ready in the base rice); looks great in a screenshot |
| eza, bat, fzf, zoxide, ripgrep, fd, lazygit | modern `ls`, `cat`, finder, `cd`, search, git UI | Installed (base rice) | Colors that match the rice in every command |
| Neovim | editor | Installed (base rice) | Jade & Tide gives it a color scheme when you have no config of your own |
| yazi, ranger, lf, nnn | terminal file managers | Available | yazi shows image previews in kitty / Ghostty |
| cava | audio visualizer | Available | Bars dancing to the music; needs sound playing |
| cmatrix, lolcat, figlet, htop, glow | eye candy and small tools | Available | Rain of letters, rainbow text, banners, Markdown in the terminal |
| neofetch, pipes.sh, tty-clock | eye candy | AUR / source | neofetch is unmaintained: use fastfetch |

## Themes: GTK, Qt, icons, cursors

| Tool | Role | State | Why it matters |
|---|---|---|---|
| adw-gtk3 / adw-gtk3-dark | GTK 3 theme that looks like GTK 4's | Installed (base rice) | One look for GTK 3 and 4 apps; Jade & Tide colors it from `apply.sh` (`gtk.css`) |
| nwg-look | GTK theme, icons, cursor and fonts picker | Installed | Try themes with clicks before writing `[look]` |
| gnome-themes-extra, materia-gtk-theme | GTK themes | Available | Ready-made themes for `[look] gtk_theme` |
| Catppuccin, Arc, Tokyo Night… GTK themes | GTK themes | AUR / source | Popular palettes: copy their colors into your rice's `gtk.css` instead |
| qt6ct | Qt 6 apps' theme, icons and fonts | Installed | Makes Qt apps (and Quickshell's dialogs) follow the rice |
| qt5ct, Kvantum (+ kvantum-qt5) | Qt 5 settings / SVG Qt theme engine | Available | Kvantum gives Qt apps rounded, translucent themes |
| Papirus (Dark / Light) | icon theme | Installed | Thousands of icons, recolorable folders |
| breeze-icons | icon theme | Available | KDE's icons, a cleaner flat look |
| Tela and other icon themes | icon themes | AUR / source | Ship them as a `[[download]]` of your rice instead |
| capitaine-cursors | cursor theme | Installed | macOS-like cursors, dark and light |
| Bibata and other cursors | cursor themes | AUR / source | Also possible as a `[[download]]` of your rice |

## Fonts

| Tool | Role | State | Why it matters |
|---|---|---|---|
| Inter | interface font | Installed | Clean UI text; Jade & Tide's font |
| JetBrains Mono | code font | Installed | Jade & Tide's terminal font |
| Symbols Nerd Font (`ttf-nerd-fonts-symbols`) | icon glyphs for bars and prompts | Installed | Makes every Nerd Font icon in waybar, starship and eza show up with any font |
| Noto fonts, Noto Color Emoji | every language, emoji | Installed | No missing characters |
| JetBrains Mono, Fira Code, Cascadia Code, Iosevka, Geist Mono Nerd Fonts | patched code fonts | Available | The usual rice fonts, icons built in |
| Fira Sans, Font Awesome | interface font / icon font | Available | Font Awesome is what many waybar configs online expect |
| Any other font | — | `[[download]]` | A rice can ship a font file it is allowed to share (credit it) |

## Colors and palettes

| Tool | Role | State | Why it matters |
|---|---|---|---|
| matugen | Material You palette from a wallpaper, written into templates | Available | Change the wallpaper, get a matching bar, terminal and GTK in one command |
| hyprpicker | pick a color on screen | Installed | See above |
| pywal / wallust / hellwal | palette from a wallpaper | AUR / source | The classic tools of the scene; matugen covers the same need from the official repositories |

## Screenshots, recording, clipboard

| Tool | Role | State | Why it matters |
|---|---|---|---|
| grim + slurp | screenshot, zone selection | Installed | Print / Shift+Print; what `rice shot` and Nakaniwa's own tools use |
| swappy, satty | annotate a screenshot | Available | Arrows and blur before sharing your rice |
| wf-recorder | screen recording | Available | Record a video of your rice (uses the same capture as grim, which works) |
| OBS Studio | recording / streaming | Available, to test | Screen capture goes through PipeWire; WirePlumber is not installed in the instance, so this may need work |
| wl-clipboard, cliphist, wtype | clipboard, clipboard history, typing text from scripts | Installed (wtype: base rice, the dock's "New tab" for Ghostty) | Super+C history; text is shared with the Windows clipboard |

## Everyday apps the base rice dresses

Installed with Jade & Tide (`[packages]` of `box/desktop/base/rice.toml`) and themed by its
`apply.sh`, Ubuntu 26.04's apps where Arch has them: Firefox, Thunar (+ File Roller), Text Editor, Loupe (images), Papers (PDF), Resources (system monitor), mpv
(+ mpv-mpris), pavucontrol, Calculator, Clocks, Characters, Disks (gnome-calculator, gnome-clocks,
gnome-characters, gnome-disk-utility), Disk Usage Analyzer, Fonts, Logs (baobab, gnome-font-viewer,
gnome-logs), playerctl. VS Code (Code - OSS) left the base on 2026-12-06 (Text Editor edits code, as
on Ubuntu); `sudo pacman -S code` brings it back, still dressed. A rice made with
`rice new my-rice --like base` keeps them; a rice from scratch lists what it needs. Zathura, btop and Mousepad
left the base on 2026-12-05 for Papers, Resources and Text Editor; zathura and btop are still dressed
when you install them.

## The base, package by package

What the setup (`distros/arch/setup-wsl.sh`, list `want`) installs, and why it stays. Audit of
2026-12-05 against Ubuntu Desktop 26.04: the base keeps one tool per job; other tools stay
possible for rices and other instances (lines above), not installed by default.

| Package(s) | Kept for |
|---|---|
| hyprland, xdg-desktop-portal-hyprland, hyprland-guiutils, hyprpolkitagent | the desktop, its portals, its dialogs, password prompts |
| gcc, make, pkgconf, cmake, patch, git, hyprwayland-scanner, wayland-protocols, lz4, curl | building the patched aquamarine, naka-stream and the title bars (again at each Hyprland version) |
| mesa, mesa-utils | the GPU (d3d12); `eglinfo` checks it at the end of the setup |
| glmark2 | `Nakaniwa.exe --bench-full` |
| python, lua, jq, inotify-tools, dconf, libnotify | the Nakaniwa tools, `rice dev`, notifications from scripts |
| waybar, mako, rofi, swaybg, quickshell (base rice) | the bar, notifications, launcher, wallpaper, dock / Activities / quick settings |
| ghostty, foot | the terminal (Ghostty) and the fast one (foot, ~15 ms key → screen) |
| firefox, thunar, gvfs, tumbler, gnome-text-editor, xdg-user-dirs | browser, files (trash, thumbnails), Text Editor (Ubuntu's), the folders of an Ubuntu home |
| wl-clipboard, cliphist, grim, slurp, hyprshot, hyprpicker, yad | clipboard and its history, screenshots, color picker, the clock's calendar |
| fonts, papirus-icon-theme, adw-gtk-theme, capitaine-cursors, qt6ct, nwg-look, xdg-desktop-portal-gtk | the look of GTK and Qt apps; nwg-look is the Nakaniwa menu's "App theme" |
| fastfetch, starship | the terminal's banner and prompt |

Out of the base on 2026-12-05 (the setup removes them once, unless the current rice names them):
**kitty** (a third terminal; the bench now scrolls Ghostty), **wofi** (rofi does the same; the
`wofi` component installs it), **hyprpaper** (unused: swaybg draws the wallpaper),
**vulkan-tools** (unused), **mousepad**, **zathura**, **btop** (Ubuntu's Text Editor, Papers and
Resources instead). Removing them freed ~90 MB on disk and nothing at run time: none of
them ran on an idle desktop. Installed by hand during development and not by the setup:
shellcheck, wtype, hyprlock.

## Not on WSL

| Tool | Why |
|---|---|
| Display managers and boot splash (SDDM, greetd, Plymouth) | WSL has no boot screen and no login screen: `Nakaniwa.exe` starts the desktop |
| brightnessctl, light | no backlight to drive; the window's brightness is Windows' |
| Night light tools (hyprsunset, gammastep, wlsunset) | they change the monitor's colors, which the Nakaniwa window does not see; Nakaniwa's own night light is a warm overlay veil (Settings › Displays) |
| network-manager-applet, blueman | network and Bluetooth belong to Windows |
| Several monitors, VRR, mode switching | Nakaniwa shows one virtual screen in one window |
| Animated Ghostty shaders (cursor trail…), video wallpapers | they redraw all the time; each frame is copied on WSL (~100 % of a core for Ghostty's loop) |

## Keeping this page true

This list was made by asking pacman inside the instance, one package at a time: `pacman -Q <name>`
(installed) and `pacman -Si <name>` (available, and from which repository). To refresh a line:

```bash
wsl -d Nakaniwa-Arch -- pacman -Q waybar        # installed?
wsl -d Nakaniwa-Arch -- pacman -Si fuzzel       # in the official repositories?
```

When a component is added to `box/desktop/look/components/`, or the setup or the base rice installs a
new tool, update its line here.

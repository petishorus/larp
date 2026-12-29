#!/usr/bin/env bash
# Porcelain everywhere: the colors of GTK apps (GTK 3: Thunar; GTK 4 / libadwaita: Text Editor, Papers,
# Resources, Loupe, Ghostty's title bar, dialogs), Qt, Firefox, the terminal and its tools.
# Made from the default look's apply.sh (box/desktop/base/apply.sh), in this rice's colors.

# A light desktop (the look engine asks for dark apps by default)
gsettings set org.gnome.desktop.interface color-scheme prefer-light 2>/dev/null
sed -i 's/^gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=0/' "$CFG/gtk-3.0/settings.ini" "$CFG/gtk-4.0/settings.ini"

porcelain_css() {
  cat <<'CSS'
/* Porcelain — written by the Nakaniwa rice "porcelain" (rice apply porcelain); removed by another rice */
@define-color accent_color #2450a4;
@define-color accent_bg_color #2450a4;
@define-color accent_fg_color #ffffff;
@define-color destructive_color #c2413f;
@define-color destructive_bg_color #c2413f;
@define-color destructive_fg_color #ffffff;
@define-color success_color #2c8069;
@define-color success_bg_color #2c8069;
@define-color warning_color #3d6cc4;
@define-color error_color #c2413f;
@define-color window_bg_color #fafaf8;
@define-color window_fg_color #22303f;
@define-color view_bg_color #f5f6f4;
@define-color view_fg_color #22303f;
@define-color headerbar_bg_color #f5f6f4;
@define-color headerbar_fg_color #22303f;
@define-color headerbar_border_color #dde4e8;
@define-color headerbar_backdrop_color #fafaf8;
@define-color headerbar_shade_color rgba(15, 28, 43, 0.10);
@define-color sidebar_bg_color #eef0f0;
@define-color sidebar_fg_color #22303f;
@define-color sidebar_backdrop_color #eef0f0;
@define-color secondary_sidebar_bg_color #fafaf8;
@define-color card_bg_color #e9edee;
@define-color card_fg_color #22303f;
@define-color dialog_bg_color #e9edee;
@define-color dialog_fg_color #22303f;
@define-color popover_bg_color #e9edee;
@define-color popover_fg_color #22303f;
@define-color thumbnail_bg_color #e9edee;
@define-color shade_color rgba(15, 28, 43, 0.10);
CSS
}
porcelain_gtk3() {   # GTK 3 only: selections in the accent color (Thunar's side bar and files, lists)
  cat <<'CSS'
placessidebar row:selected, placessidebar row:selected:backdrop,
treeview.view:selected, treeview.view:selected:backdrop, iconview:selected, .view:selected,
list row:selected { background-color: rgba(44, 128, 105, 0.28); color: #0f1c2b; }
placessidebar row:hover { background-color: rgba(31, 129, 152, 0.10); }
entry:focus, .location-bar entry:focus { box-shadow: inset 0 0 0 1px #2450a4; }
CSS
}
for v in gtk-3.0 gtk-4.0; do
  mkdir -p "$CFG/$v"
  { porcelain_css; [ "$v" = gtk-3.0 ] && porcelain_gtk3; } > "$CFG/$v/gtk.css"
  managed "$CFG/$v/gtk.css"
done

# The rice's own commands for its bar and widgets (assets/bin/<name>.sh -> ~/.local/bin/<name>)
for f in "$HERE"/assets/bin/*.sh; do
  [ -f "$f" ] || continue
  install -m 755 "$f" "$BIN/$(basename "$f" .sh)"; managed "$BIN/$(basename "$f" .sh)"
done

# Ghostty's native tabs (Ctrl+Shift+T) in Porcelain: a slim bar, the current tab underlined in the accent color
printf 'gtk-custom-css = %s\n' "$HERE/assets/ghostty/tabs.css" >> "$FULL/ghostty.conf"
ln -sfn "$HERE/assets/fastfetch/logo.txt" "$FULL/fastfetch-logo.txt"   # fastfetch wants a fixed path
managed "$FULL/fastfetch-logo.txt"
# The prompt (starship pills), a greeting (fastfetch), and a title for each tab and window, as in
# GNOME's terminals: the folder at the prompt ("~/projects"), the command while it runs ("htop")
{
  printf 'export STARSHIP_CONFIG=%q\n' "$HERE/assets/starship.toml"
  printf 'NAKA_FASTFETCH=%q\n' "$HERE/assets/fastfetch"
  cat <<'RC'
# no "[WARN] Scanning current directory timed out" lines in big folders (Windows' own ones)
export STARSHIP_LOG=error
# The banner of each new terminal window (not in the shells started inside it)
if [ -z "${NAKA_NO_GREETING:-}${NAKA_GREETED:-}" ] && [ -n "${WAYLAND_DISPLAY:-}" ] && command -v fastfetch >/dev/null; then
  export NAKA_GREETED=1
  # the big logo needs about 90 columns: a narrower window gets a compact banner, a tiny one none.
  # foot starts the shell before the window has its final size: wait for it (at most 0.2 s)
  [ "${TERM:-}" = foot ] && ( trap 'exit 0' WINCH; sleep 0.2 & wait $! )
  naka_cols=$(tput cols 2>/dev/null || echo 80)
  if [ "$naka_cols" -ge 92 ]; then fastfetch --config "$NAKA_FASTFETCH/config.jsonc" 2>/dev/null
  elif [ "$naka_cols" -ge 44 ]; then fastfetch --config "$NAKA_FASTFETCH/compact.jsonc" 2>/dev/null; fi
  unset naka_cols
fi
naka_title() { printf '\033]0;%s\007' "${PWD/#$HOME/\~}"; naka_ready=1; }
naka_preexec() { # the first command typed after a prompt (bash has no history of it yet), 40 characters at most
  [ "${naka_ready:-}" = 1 ] || return 0
  local c="$BASH_COMMAND"
  case "$c" in _*|starship*|naka_*|\\*|builtin*) return 0 ;; esac   # the prompt's own hooks (zoxide after us; \builtin true)
  naka_ready=
  [ "${#c}" -gt 40 ] && c="${c:0:39}…"
  printf '\033]0;%s\007' "$c"
}
command -v starship >/dev/null && eval "$(starship init bash)"
PROMPT_COMMAND+=(naka_title)   # last: Arch's own title (user@host:dir) is set before it
# starship uses PS0 on bash 5, not the DEBUG trap; "$_" keeps the last argument for the command
trap 'naka_preexec "$_"' DEBUG
# Modern tools, in the rice's colors (they use the terminal palette): eza, bat, fzf, zoxide
if command -v eza >/dev/null; then
  alias ls='eza --icons=auto --group-directories-first' ll='eza -l --icons=auto --git --group-directories-first' \
        la='eza -la --icons=auto --git --group-directories-first' tree='eza --tree --icons=auto'
fi
export BAT_THEME=ansi
export FZF_DEFAULT_OPTS="--height=40% --layout=reverse --border=rounded --info=inline-right --pointer=▌ --marker=▍
  --color=fg:#22303f,bg:-1,hl:#2450a4,fg+:#0f1c2b,bg+:#cfdcee,hl+:#3d6cc4,info:#5c6b7a,prompt:#2c8069
  --color=pointer:#2450a4,marker:#2c8069,spinner:#1f8198,header:#6c5bb5,border:#b9c5ce,gutter:-1"
command -v fd >/dev/null && export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
[ -f /usr/share/fzf/key-bindings.bash ] && . /usr/share/fzf/key-bindings.bash      # Ctrl+R, Ctrl+T, Alt+C
[ -f /usr/share/fzf/completion.bash ] && . /usr/share/fzf/completion.bash
command -v zoxide >/dev/null && eval "$(zoxide init bash)"                          # z <part of a folder>
command -v nvim >/dev/null && export EDITOR=nvim VISUAL=nvim
RC
} | shell_rc

# The everyday apps in Porcelain: video (mpv), git (lazygit), editor (Neovim); zathura and btop
# when you install them (Papers and Resources, the defaults, are GTK 4: gtk.css above),
# their settings read straight from the rice (live with rice dev).
link_config zathura "$HERE"
link_config mpv "$HERE"
mkdir -p "$CFG/lazygit" "$CFG/btop/themes" "$HOME/.local/share/nvim/site/colors"
ln -sfn "$HERE/assets/lazygit/config.yml" "$CFG/lazygit/config.yml"
ln -sfn "$HERE/assets/btop/porcelain.theme" "$CFG/btop/themes/porcelain.theme"
ln -sfn "$HERE/assets/nvim/colors/porcelain.lua" "$HOME/.local/share/nvim/site/colors/porcelain.lua"
managed "$CFG/lazygit/config.yml" "$CFG/btop/themes/porcelain.theme" "$HOME/.local/share/nvim/site/colors/porcelain.lua"
if [ ! -e "$CFG/btop/btop.conf" ]; then                     # btop rewrites its own file: only a first one
  printf 'color_theme = "porcelain"\ntheme_background = false\nrounded_corners = true\nvim_keys = true\n' > "$CFG/btop/btop.conf"
else
  sed -i 's/^color_theme = .*/color_theme = "porcelain"/; s/^theme_background = .*/theme_background = false/' "$CFG/btop/btop.conf"
fi
# Text Editor (Ubuntu's): Porcelain colors in its pages (GtkSourceView scheme), dark, line numbers
mkdir -p "$HOME/.local/share/gtksourceview-5/styles"
ln -sfn "$HERE/assets/gtksourceview/porcelain.xml" "$HOME/.local/share/gtksourceview-5/styles/porcelain.xml"
managed "$HOME/.local/share/gtksourceview-5/styles/porcelain.xml"
if command -v gsettings >/dev/null && gsettings list-keys org.gnome.TextEditor >/dev/null 2>&1; then
  gsettings set org.gnome.TextEditor style-scheme 'porcelain'
  gsettings set org.gnome.TextEditor style-variant 'light'
  gsettings set org.gnome.TextEditor show-line-numbers true
  gsettings set org.gnome.TextEditor highlight-current-line true
  gsettings set org.gnome.TextEditor restore-session false
fi
if [ ! -e "$CFG/nvim" ]; then                               # your own Neovim setup is left alone
  mkdir -p "$CFG/nvim"; ln -sfn "$HERE/assets/nvim/init.lua" "$CFG/nvim/init.lua"; managed "$CFG/nvim"
fi
# VS Code (Code - OSS, not in the base: installed by you) in Porcelain, a native Wayland window, no AI panel. Settings of your own
# (a file without our "// Nakaniwa" line) are left alone.
if command -v code >/dev/null; then
  vsc="$CFG/Code - OSS/User"
  if [ ! -e "$vsc/settings.json" ] || grep -q '"// \(Nakaniwa\|LARP\)": "' "$vsc/settings.json"; then
    mkdir -p "$vsc"; cp "$HERE/assets/code/settings.json" "$vsc/settings.json"
  fi
  [ -e "$CFG/code-flags.conf" ] || printf -- '--ozone-platform-hint=auto\n--enable-wayland-ime\n' > "$CFG/code-flags.conf"
fi
# The apps grid shows apps, as on Ubuntu, not the helpers that came with them (they still open
# files and stay reachable: the archive manager from Thunar, the mixer from the sound icon, the
# GTK theme from the Nakaniwa menu). A copy of their entry with NoDisplay=true, in your own folder;
# a file of your own there (without our line) is left alone.
hide_app() {
  local src="/usr/share/applications/$1" dst="$HOME/.local/share/applications/$1"
  [ -f "$src" ] || return 0
  if [ -e "$dst" ] && ! grep -q '^X-Nakaniwa-Hidden=true' "$dst"; then return 0; fi
  mkdir -p "${dst%/*}"
  sed '0,/^\[Desktop Entry\]/s//[Desktop Entry]\nNoDisplay=true\nX-Nakaniwa-Hidden=true/' "$src" > "$dst"
}
for app in xfce4-about.desktop yad-icon-browser.desktop yad-settings.desktop nwg-look.desktop \
           org.gnome.FileRoller.desktop org.pulseaudio.pavucontrol.desktop; do hide_app "$app"; done
# Which app opens what (double click in Thunar, links, xdg-open)
if command -v xdg-mime >/dev/null; then
  mime() { local app="$1"; shift; [ -f "/usr/share/applications/$app" ] && xdg-mime default "$app" "$@" 2>/dev/null; }
  mime org.gnome.Loupe.desktop image/png image/jpeg image/gif image/webp image/bmp image/tiff image/svg+xml image/avif
  mime org.gnome.Papers.desktop application/pdf application/epub+zip application/x-cbz image/vnd.djvu
  mime mpv.desktop video/mp4 video/x-matroska video/webm video/quicktime video/x-msvideo audio/mpeg audio/flac audio/ogg audio/x-wav audio/mp4
  mime org.gnome.FileRoller.desktop application/zip application/x-tar application/x-compressed-tar \
       application/x-xz-compressed-tar application/x-7z-compressed application/vnd.rar application/zstd
  mime org.gnome.TextEditor.desktop text/plain text/x-python text/x-shellscript application/json text/markdown        text/x-csrc text/x-c++src application/javascript
  mime thunar.desktop inode/directory
  mime firefox.desktop text/html x-scheme-handler/http x-scheme-handler/https
fi

# Qt apps in the same colors (qt6ct, Fusion style; QT_QPA_PLATFORMTHEME=qt6ct is set by Nakaniwa)
mkdir -p "$CFG/qt6ct/colors"
qc() { printf '#ff%s, ' "$@" | sed 's/, $//'; }   # Qt order: WindowText Button Light Midlight Dark Mid Text BrightText ButtonText Base Window Shadow Highlight HighlightedText Link LinkVisited AlternateBase NoRole ToolTipBase ToolTipText PlaceholderText
on=$(qc 22303f dde4e8 d3dce2 cfdcee c9d2d8 e9edee 22303f ffffff 22303f f5f6f4 fafaf8 000000 2450a4 f5f6f4 a9782a 6c5bb5 e9edee 000000 e9edee 22303f 5c6b7a)
off=$(qc 8492a0 e9edee d3dce2 cfdcee c9d2d8 e9edee 8492a0 ffffff 8492a0 f5f6f4 fafaf8 000000 b9c5ce 5c6b7a a9782a 6c5bb5 e9edee 000000 e9edee 22303f 8492a0)
printf '[ColorScheme]\nactive_colors=%s\ndisabled_colors=%s\ninactive_colors=%s\n' "$on" "$off" "$on" > "$CFG/qt6ct/colors/porcelain.conf"
cat > "$CFG/qt6ct/qt6ct.conf" <<QT
[Appearance]
color_scheme_path=$CFG/qt6ct/colors/porcelain.conf
custom_palette=true
icon_theme=Papirus-Porcelain
standard_dialogs=gtk3
style=Fusion

[Fonts]
fixed="JetBrains Mono,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
general="Inter,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
QT
managed "$CFG/qt6ct/qt6ct.conf" "$CFG/qt6ct/colors/porcelain.conf"

# Folders in the rice's color: a small icon theme of our own on top of Papirus-Light (its blue folders); apps keep their own icons
folder_icons() {
  local src=/usr/share/icons/Papirus dst="$HOME/.local/share/icons/Papirus-Porcelain"
  [ -f "$src/index.theme" ] || return 0
  rm -rf "$dst"; mkdir -p "$dst"
  python3 - "$src" "$dst" <<'PY'
import configparser, os, re, subprocess, sys
src, dst = sys.argv[1:]
idx = configparser.ConfigParser(interpolation=None, strict=False)
idx.optionxform = str
idx.read(os.path.join(src, "index.theme"))
dirs = []
for d in idx["Icon Theme"]["Directories"].split(","):
    d = d.strip()
    if not d.endswith("/places") or not os.path.isdir(os.path.join(src, d)):
        continue
    made = 0
    for f in os.listdir(os.path.join(src, d)):
        m = re.match(r"^(folder|user)-blue(-.*)?\.svg$", f)
        if not m:
            continue
        os.makedirs(os.path.join(dst, d), exist_ok=True)
        os.symlink(os.path.join(src, d, f), os.path.join(dst, d, m.group(1) + (m.group(2) or "") + ".svg"))
        made += 1
    if made:
        dirs.append(d)
# Apps keep their own icons, as on Ubuntu: the icon an app installs (hicolor, else pixmaps) is
# linked here, so that it wins over Papirus' restyled one (Qt and GTK both read this folder first).
apps_dir = "apps-own"
# Except where the app's own icon is not the one people know (owner's choice): Ghostty's whole
# ghost, VS Code's blue logo (Code - OSS ships a generic one), Thunar's drawer (its own: a hammer).
# Papirus draws those; they are linked from the installed theme, nothing is copied.
papirus = {"com.mitchellh.ghostty": "com.mitchellh.ghostty",
           "com.visualstudio.code.oss": "com.visualstudio.code",
           "org.xfce.thunar": "org.xfce.thunar"}
for icon, alt in papirus.items():
    p = f"{src}/64x64/apps/{alt}.svg"
    if os.path.exists(p):
        os.makedirs(os.path.join(dst, apps_dir), exist_ok=True)
        os.symlink(p, os.path.join(dst, apps_dir, icon + ".svg"))
for name in os.listdir("/usr/share/applications"):
    if not name.endswith(".desktop"):
        continue
    try:
        icon = next((l[5:].strip() for l in open(os.path.join("/usr/share/applications", name), errors="ignore")
                     if l.startswith("Icon=")), "")
    except OSError:
        continue
    if not icon or "/" in icon or icon in papirus:
        continue
    cands = [f"/usr/share/icons/hicolor/scalable/apps/{icon}.svg"]
    cands += [f"/usr/share/icons/hicolor/{s}x{s}/apps/{icon}.png" for s in (512, 256, 192, 128, 96, 64, 48)]
    cands += [f"/usr/share/pixmaps/{icon}.svg", f"/usr/share/pixmaps/{icon}.png"]
    p = next((c for c in cands if os.path.exists(c)), None)
    if not p:
        continue
    os.makedirs(os.path.join(dst, apps_dir), exist_ok=True)
    if p.endswith(".svg"):
        # drawn once to a 256 px picture by librsvg (what GNOME uses): Qt's own SVG reader
        # (the dock, the apps grid) knows only SVG Tiny and drew some icons wrong (Loupe on a
        # black square); a link to the SVG when that fails
        png = os.path.join(dst, apps_dir, icon + ".png")
        if not os.path.exists(png) and subprocess.run(
                ["rsvg-convert", "-w", "256", "-h", "256", "-a", "-o", png, p],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0:
            continue
        if os.path.exists(png):
            continue
    link = os.path.join(dst, apps_dir, icon + os.path.splitext(p)[1])
    if not os.path.lexists(link):
        os.symlink(p, link)
if os.path.isdir(os.path.join(dst, apps_dir)):
    dirs.append(apps_dir)
with open(os.path.join(dst, "index.theme"), "w") as out:
    out.write("[Icon Theme]\nName=Papirus-Porcelain\nComment=Papirus-Light with the accent color (blue) folders and the apps' own icons, by Nakaniwa\n")
    out.write("Inherits=Papirus-Light,Papirus,breeze,hicolor\nDirectories=" + ",".join(dirs) + "\n")
    for d in dirs:
        if d == apps_dir:
            out.write("\n[" + d + "]\nSize=256\nMinSize=16\nMaxSize=512\nType=Scalable\nContext=Applications\n")
        else:
            out.write("\n[" + d + "]\n" + "".join(f"{k}={v}\n" for k, v in idx[d].items()))
PY
  managed "$dst"
  gsettings set org.gnome.desktop.interface icon-theme Papirus-Porcelain 2>/dev/null
  sed -i 's/^gtk-icon-theme-name=.*/gtk-icon-theme-name=Papirus-Porcelain/' "$CFG/gtk-3.0/settings.ini" "$CFG/gtk-4.0/settings.ini" 2>/dev/null
}
folder_icons

# Firefox in Porcelain: its window (userChrome.css) and its own pages (userContent.css), in every
# profile. A first profile is made if Firefox never ran. A user.js of your own is left alone.
firefox_theme() {
  local roots=("$HOME/.mozilla/firefox" "$CFG/mozilla/firefox") root p profiles=() js
  command -v firefox >/dev/null || return 0
  if [ ! -f "${roots[0]}/profiles.ini" ] && [ ! -f "${roots[1]}/profiles.ini" ] && ! pgrep -x firefox >/dev/null; then
    say "Firefox: first profile"
    timeout 40 firefox --headless --screenshot /tmp/naka-firefox.png about:blank >/dev/null 2>&1; rm -f /tmp/naka-firefox.png
  fi
  for root in "${roots[@]}"; do
    [ -f "$root/profiles.ini" ] || continue
    while IFS= read -r p; do
      case "$p" in /*) ;; *) p="$root/$p" ;; esac
      [ -d "$p" ] && profiles+=("$p")
    done < <(sed -n 's/^Path=//p' "$root/profiles.ini")
  done
  for p in "${profiles[@]}"; do
    mkdir -p "$p/chrome"
    cp "$HERE/assets/firefox/userChrome.css" "$HERE/assets/firefox/userContent.css" "$p/chrome/"
    managed "$p/chrome/userChrome.css" "$p/chrome/userContent.css"
    js="$p/user.js"
    if [ ! -e "$js" ] || grep -q 'Nakaniwa rice porcelain' "$js"; then
      cat > "$js" <<'JS'
// Written by the Nakaniwa rice porcelain (Porcelain); removed when another rice is applied.
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);  // userChrome.css
user_pref("browser.tabs.inTitlebar", 0);          // the title bar is Nakaniwa's (hide, maximize, close)
user_pref("ui.systemUsesDarkTheme", 0);
user_pref("browser.theme.toolbar-theme", 1);
user_pref("browser.theme.content-theme", 1);
user_pref("browser.aboutwelcome.enabled", false);
user_pref("browser.newtabpage.activity-stream.showSponsoredTopSites", false);   // a calm new tab
user_pref("browser.newtabpage.activity-stream.showSponsored", false);
user_pref("browser.newtabpage.activity-stream.showWeather", false);
user_pref("browser.newtabpage.activity-stream.system.showWeather", false);
user_pref("browser.toolbars.bookmarks.visibility", "never");
JS
      managed "$js"
    fi
  done
  [ ${#profiles[@]} -gt 0 ] && say "Firefox: Porcelain in ${#profiles[@]} profile(s) (restart Firefox to see it)"
  return 0
}
firefox_theme

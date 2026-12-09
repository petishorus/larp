#!/usr/bin/env bash
# =============================================================================
#  Ricing extension — install (inside the LARP instance, as the normal user)
#  Adds the `rice` command (~/.local/bin/rice) over the Box's look engine. The Box's default look
#  needs none of this (decision 0017, step 4). Run by distros/arch/setup-wsl.sh unless
#  LARP_EXTENSIONS leaves "ricing" out, or by `larp-ext install ricing`; safe to re-run. Its
#  manifest is extension.toml (extension contract v0, decision 0017 § 6).
# =============================================================================
set -u
W="${WSLD_ROOT:-$HOME/.local/share/wsl-desktop}"
[ -f "$W/extensions/ricing/rice" ] || { echo "Ricing: $W/extensions/ricing not found (run setup-wsl.sh)"; exit 1; }
chmod +x "$W/extensions/ricing/rice" "$W"/extensions/ricing/*.sh "$W"/extensions/ricing/*.py 2>/dev/null
mkdir -p "$HOME/.local/bin" "$HOME/.config/wsl-desktop/rices"
ln -sfn "$W/extensions/ricing/rice" "$HOME/.local/bin/rice"
# "Make a rice" (the app, extensions/ricing/app/): in the apps grid, the launcher, and pinned to the
# dock once (unpinning it there is kept: the mark file says it was pinned already)
mkdir -p "$HOME/.local/share/applications" "$HOME/.local/share/icons/hicolor/scalable/apps"
chmod +x "$W/extensions/ricing/app/app.sh"
cp "$W/extensions/ricing/app/larp-make-rice.svg" "$HOME/.local/share/icons/hicolor/scalable/apps/larp-make-rice.svg"
printf '[Desktop Entry]\nType=Application\nName=Make a rice\nComment=Make your own look for LARP with an AI (claude.ai, Claude Desktop, ChatGPT, Gemini…)\nIcon=larp-make-rice\nExec=%s/.local/bin/rice make\nStartupWMClass=larp-make-rice\nCategories=Settings;DesktopSettings;\nKeywords=rice;theme;look;ai;claude;chatgpt;wallpaper;customize;\n' \
  "$HOME" > "$HOME/.local/share/applications/larp-make-rice.desktop"
pins="$HOME/.config/wsl-desktop/full/dock-pins"; mark="$HOME/.config/wsl-desktop/full/.make-a-rice-pinned"
if [ ! -e "$mark" ]; then
  mkdir -p "${pins%/*}"
  # no file yet: the dock's defaults (box/desktop/base/assets/quickshell/Pins.qml), then this app
  [ -f "$pins" ] || printf '%s\n' firefox thunar com.mitchellh.ghostty org.gnome.TextEditor > "$pins"
  grep -qx larp-make-rice "$pins" || echo larp-make-rice >> "$pins"
  touch "$mark"
fi
echo "Ricing: the rice command is installed (rice list, rice new, rice apply…)"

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
# "Make a rice" in the apps grid and the launcher: pick a rice and an AI, no command to type
mkdir -p "$HOME/.local/share/applications"
printf '[Desktop Entry]\nType=Application\nName=Make a rice\nComment=Change the look of LARP with an AI (claude.ai, Claude Desktop, ChatGPT, Gemini…)\nIcon=applications-graphics\nExec=%s/.local/bin/rice make\nCategories=Settings;DesktopSettings;\nKeywords=rice;theme;look;ai;claude;chatgpt;wallpaper;\n' \
  "$HOME" > "$HOME/.local/share/applications/larp-make-rice.desktop"
echo "Ricing: the rice command is installed (rice list, rice new, rice apply…)"

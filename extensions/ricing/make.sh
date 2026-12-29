#!/usr/bin/env bash
# =============================================================================
#  rice make --menu — the rofi version of "Make a rice", used when Quickshell is missing (the app
#  itself is extensions/ricing/app/): pick one of your rices or name a new one, pick your AI, and
#  Nakaniwa opens what is needed:
#    - a chat in the browser: the chat's page on Windows + the rice chat window (it copies the
#      first message; every answer you copy is written and shown at once);
#    - Claude Desktop: the sentence to paste in the clipboard + rice dev (or rice connect first);
#    - an agent or an editor: rice edit (VS Code or the file manager) + a terminal in the folder;
#    - help: rice ai, every way step by step.
#  Dialogs with rofi (wofi if missing), like naka-menu.
# =============================================================================
set -u
export NAKA_ROOT="${NAKA_ROOT:-$HOME/.local/share/nakaniwa}"
RICE="$NAKA_ROOT/extensions/ricing/rice"
USER_RICES="$HOME/.config/nakaniwa/rices"
THEME="$NAKA_ROOT/box/desktop/menu.rasi"
[ -f "$HOME/.config/rofi/larp-menu.rasi" ] && THEME="$HOME/.config/rofi/larp-menu.rasi"   # a rice from before 3.0.0
[ -f "$HOME/.config/rofi/naka-menu.rasi" ] && THEME="$HOME/.config/rofi/naka-menu.rasi"

pick() { # pick <prompt> <width>: one line of stdin
  if command -v rofi >/dev/null; then
    rofi -dmenu -i -p "$1" -theme "$THEME" -theme-str "window { width: $2px; } listview { columns: 1; lines: 7; }
      element { orientation: horizontal; padding: 7px 10px; } element-text { horizontal-align: 0; }" 2>/dev/null
  else wofi --dmenu --insensitive --prompt "$1" --width "$2" 2>/dev/null; fi
}
ask() { # ask <prompt> <hint>: a line the user types (empty if they press Escape)
  if command -v rofi >/dev/null; then
    rofi -dmenu -p "$1" -mesg "$2" -theme "$THEME" -theme-str "window { width: 760px; } listview { lines: 0; }" \
      < /dev/null 2>/dev/null
  else wofi --dmenu --prompt "$1 ($2)" --width 760 --lines 1 < /dev/null 2>/dev/null; fi
}
say() { notify-send -a Nakaniwa "$1" "${2:-}" 2>/dev/null || true; }
term() { # term <title> <command>: a terminal window running it, which stays open at the end
  local cmd="$2; echo; read -r -p 'Press Enter to close this window.' _"
  if command -v ghostty >/dev/null; then ghostty --title="$1" -e bash -lc "$cmd" >/dev/null 2>&1 &
  else foot --title "$1" bash -lc "$cmd" >/dev/null 2>&1 & fi
}
windows_open() { (cd /mnt/c && explorer.exe "$1" >/dev/null 2>&1 &) ; }   # a page or folder on Windows
to_windows_clipboard() { # text of stdin into the Windows clipboard
  local f; f=$(mktemp --suffix=.txt); cat > "$f"
  powershell.exe -NoProfile -Command "Get-Content -Raw -Encoding UTF8 -LiteralPath '$(wslpath -w "$f")' | Set-Clipboard" >/dev/null 2>&1
  local r=$?; rm -f "$f"; return $r
}

[ -x "$RICE" ] || [ -f "$RICE" ] || { say "Make a rice" "The Ricing extension is not installed."; exit 1; }

# --- 1. which rice ---------------------------------------------------------------------------------
mine=()
for d in "$USER_RICES"/*/; do
  [ -f "$d/rice.toml" ] && grep -q '^engine *= *"full"' "$d/rice.toml" && mine+=("$(basename "$d")")
done
choice=$( { for r in "${mine[@]}"; do echo "Go on with  $r"; done
            echo "New rice: a copy of the default look (Jade & Tide)"
            echo "New rice: from the template (a blue night look, more to rebuild)"; } | pick "Make a rice" 620)
[ -n "$choice" ] || exit 0
new=0
case "$choice" in
  "Go on with  "*) id=${choice#Go on with  } ;;
  "New rice"*)
    name=$(ask "Name of your rice" "Lowercase letters, digits and -, for example autumn-night")
    [ -n "$name" ] || exit 0
    id=$(printf '%s' "$name" | tr '[:upper:] _' '[:lower:]--' | tr -cd 'a-z0-9-' | sed 's/^-*//; s/--*/-/g' | cut -c1-31)
    like=(); case "$choice" in *"Jade & Tide"*) like=(--like base) ;; esac
    out=$(bash "$RICE" new "$id" "${like[@]}" 2>&1) || { say "Could not make the rice $id" "$out"; exit 1; }
    new=1; say "Rice $id created" "In ~/.config/nakaniwa/rices/$id" ;;
  *) exit 0 ;;
esac

# --- 2. which AI -----------------------------------------------------------------------------------
if bash "$RICE" ai "$id" 2>/dev/null | grep -q 'connected to this Nakaniwa'; then desk="connected: nothing to copy"
else desk="connects it first"; fi
way=$(printf '%s\n' \
  "A chat in the browser: claude.ai, ChatGPT, Gemini, Le Chat…  (free accounts welcome)" \
  "Claude Desktop  ($desk)" \
  "An agent or an editor: VS Code, Claude Code, Cursor, Codex…" \
  "Help: every way, step by step" | pick "Make $id with which AI?" 760)
[ -n "$way" ] || exit 0

idea_prompt() {
  if [ $new = 1 ]; then ask "Your idea for $id" "A feeling and colors, e.g. cosy autumn evening, orange and brown, a thin bar at the top"
  else ask "What next for $id?" "Empty: go on from where you stopped (the chat gets what was done)"; fi
}

case "$way" in
  "A chat in the browser"*)
    site=$(printf '%s\n' "claude.ai" "ChatGPT" "Gemini" "Le Chat (Mistral)" "Another chat (open it yourself)" | pick "Which chat?" 460)
    [ -n "$site" ] || exit 0
    idea=$(idea_prompt)
    case "$site" in
      claude.ai) windows_open "https://claude.ai/new" ;;
      ChatGPT) windows_open "https://chatgpt.com/" ;;
      Gemini) windows_open "https://gemini.google.com/app" ;;
      "Le Chat"*) windows_open "https://chat.mistral.ai/chat" ;;
    esac
    term "Make $id — rice chat" "rice chat $(printf '%q' "$id")${idea:+ $(printf '%q' "$idea")}" ;;
  "Claude Desktop"*)
    if [ "$desk" = "connects it first" ]; then
      term "Connect Claude Desktop" "rice connect; echo; echo 'Then: quit Claude Desktop completely and open it again, and use Make a rice again.'"
      exit 0
    fi
    idea=$(idea_prompt)
    if [ $new = 1 ]; then s="Use nakaniwa: I made the rice $id (a copy of a Nakaniwa look); make it what I describe. ${idea:-Ask me what I want.}"
    else s="Use nakaniwa: go on with my rice $id (read its files first). ${idea:-Ask me what to do next.}"; fi
    if printf '%s\n' "$s" | to_windows_clipboard; then
      say "Your first message is in the clipboard" "Open Claude Desktop, start a new chat, Ctrl+V, send. The rice shows each change at once."
    else say "Say this to Claude Desktop" "$s"; fi
    term "Make $id — rice dev" "rice dev $(printf '%q' "$id")" ;;
  "An agent"*)
    d="$USER_RICES/$id"
    term "Make $id — agent" "cd $(printf '%q' "$d") && rice edit $(printf '%q' "$id"); echo; echo 'Tell your agent: Read AGENTS.md and RECIPES.md, then <your idea>'; echo 'Keep a terminal with  rice dev $id  running to see each change.'; exec bash"
    term "Make $id — rice dev" "rice dev $(printf '%q' "$id")" ;;
  "Help"*)
    windows_open "$(wslpath -w "$NAKA_ROOT/docs")"
    term "Make $id — every way" "rice ai $(printf '%q' "$id"); echo; echo 'The full guide (English and French) is in the docs folder that just opened: AI-RICING.md, AI-RICING.fr.md'" ;;
esac

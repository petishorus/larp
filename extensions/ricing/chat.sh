#!/usr/bin/env bash
# =============================================================================
#  rice chat <name> [your idea…] [--full] — make a rice with any AI chat in a browser (claude.ai,
#  ChatGPT, Gemini, Le Chat…), with as little copying as possible:
#    - copies the first message for the chat (with your idea) to the Windows clipboard;
#    - keeps rice dev running, so every change shows at once;
#    - watches the clipboard: when you copy the AI's answer, its files are written and checked at
#      once; what the AI asked for (files, the full guide, a screenshot) or the report of a
#      problem is put in the clipboard, ready to paste back with Ctrl+V;
#    - an image copied (a file in the Explorer, "Copy image" in a browser): key i adds it to the
#      rice's wallpapers and tells the AI;
#    - keys: s screenshot, i add the copied image, o open the rice folder, r report, u undo,
#      a apply, f resync, n new chat (with what was done so far), q quit.
#  --full: the first message carries the whole documentation and every file (big chats only).
# =============================================================================
set -uo pipefail
D="$1"; shift                       # the rice folder in the instance
WSLD_ROOT="${WSLD_ROOT:-$HOME/.local/share/wsl-desktop}"
# shellcheck disable=SC1091
. "$WSLD_ROOT/extensions/ricing/lib.sh"
MODE=--compact; IDEA=()
for a in "$@"; do case "$a" in --full) MODE="" ;; *) IDEA+=("$a") ;; esac; done
ID=$(basename "$D")
E="$D"; [ -f "$D/.from" ] && [ -d "$(cat "$D/.from")" ] && E=$(cat "$D/.from")   # where files are written
CACHE="$HOME/.cache/wsl-desktop"; mkdir -p "$CACHE"
BK="$CACHE/take-backup/$(basename "$E")"
OUT="$CACHE/chat-$ID.txt"; ANS="$CACHE/chat-$ID.answer.txt"
HIST="$CACHE/chat-$ID.history.txt"   # one line per answer: what was done, for a new chat (key n)

c()    { printf '\033[1;36m[chat]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[chat]\033[0m %s\n' "$*"; }
bad()  { printf '\033[1;33m[chat]\033[0m %s\n' "$*"; }

command -v powershell.exe >/dev/null 2>&1 || { echo "rice chat needs the Windows clipboard (run it in the LARP instance). Instead: rice ask $ID / rice take $ID"; exit 1; }

# --- Windows clipboard -------------------------------------------------------------------------
to_clip() { # to_clip <file>: text to the clipboard
  powershell.exe -NoProfile -Command "Get-Content -Raw -Encoding UTF8 -LiteralPath '$(wslpath -w "$1")' | Set-Clipboard" >/dev/null 2>&1
}
WINTMP=$(wslpath "$(cd /mnt/c && cmd.exe /c 'echo %TEMP%' 2>/dev/null | tr -d '\r')" 2>/dev/null)
[ -d "$WINTMP" ] || WINTMP=$CACHE
shot_to_clip() { # a screenshot of the LARP desktop, as an image in the clipboard
  local i f="$WINTMP/larp-chat-shot.png"
  hypr_env || { bad "LARP's desktop is not running: open LARP first."; return 1; }
  command -v grim >/dev/null || { bad "grim is missing: sudo pacman -S grim"; return 1; }
  for i in 3 2 1; do printf '\r\033[1;36m[chat]\033[0m screenshot in %s… (arrange the desktop: open a menu, a window)' "$i"; sleep 1; done; echo
  grim "$f" 2>/dev/null || { bad "grim could not take the screenshot."; return 1; }
  powershell.exe -NoProfile -STA -Command "Add-Type -AssemblyName System.Windows.Forms, System.Drawing; \
    \$i = [System.Drawing.Image]::FromFile('$(wslpath -w "$f")'); [System.Windows.Forms.Clipboard]::SetImage(\$i); \$i.Dispose()" >/dev/null 2>&1 \
    || { bad "could not put the image in the clipboard: attach $(wslpath -w "$f") instead"; return 1; }
  SKIP_IMG=1     # the watcher sees this image: it is not one to add to the rice
  ok "Screenshot in the clipboard: paste it in the chat (Ctrl+V) and say what is wrong or what you like."
}

# --- what goes to the chat ---------------------------------------------------------------------
send() { # send <what it is> <file>
  if to_clip "$2"; then ok "$1 in the clipboard ($(wc -c < "$2") characters): paste it in the chat (Ctrl+V) and send."
  else bad "Could not use the clipboard: attach this file to the chat: $(wslpath -w "$2")"; fi
}
first_message() { # first_message [--update | --new]
  local hist=""; [ "${1:-}" = --new ] && [ -s "$HIST" ] && hist=$(tail -n 40 "$HIST")
  [ "${1:-}" = --new ] && set --
  RICE_IDEA="${IDEA[*]:-}" RICE_HISTORY="$hist" python3 "$KIT" bundle "$E" ${1:-$MODE} > "$OUT" || return 1
}
report() { # report [<x lines>]: what LARP says now, for the chat
  { echo "Report from LARP for the rice $ID — please fix what is wrong (same answer format)."
    [ -n "${1:-}" ] && printf '\nWhat the tool said about your last answer:\n%s\n' "$1"
    python3 "$KIT" report "$E"; } > "$CACHE/chat-$ID.report.txt"
  send "A report of the problems" "$CACHE/chat-$ID.report.txt"
}

# --- an answer was copied ------------------------------------------------------------------------
ANSWERS=0; SIZE=0
handle_answer() {
  local out needs files=() n shot=0 xs
  ANSWERS=$((ANSWERS + 1)); SIZE=$((SIZE + $(wc -c < "$ANS")))
  echo; c "answer copied: writing it into $ID"
  out=$(python3 "$KIT" take "$E" "$BK" "$ANS" 2>&1); echo "$out"
  # the history, for a new chat: the AI's first words, and the files it changed
  local said changed
  said=$(grep -vE '^[[:space:]]*($|===|```|<<<<<<<|=======|>>>>>>>)' "$ANS" | head -n 1 | cut -c1-160)
  changed=$(sed -nE 's/^ +(✓|-) ([^ ]+).*/\2/p' <<< "$out" | tr '\n' ' ')
  [ -n "$changed" ] && echo "- ${said:-(changes)} [files: ${changed% }]" >> "$HIST"
  needs=$(cat "$BK.needs" 2>/dev/null)
  while IFS= read -r n; do
    [ -n "$n" ] || continue
    case "${n,,}" in screenshot|screen|screenshot.png) shot=1 ;; *) files+=("$n") ;; esac
  done <<< "$needs"
  xs=$(grep -E '^\s+x ' <<< "$out")
  if [ ${#files[@]} -gt 0 ]; then
    python3 "$KIT" bundle "$E" --file "${files[@]}" > "$CACHE/chat-$ID.files.txt"
    [ -n "$xs" ] && printf '\nAlso, the tool said:\n%s\n' "$xs" >> "$CACHE/chat-$ID.files.txt"
    send "What the AI asked for (${files[*]})" "$CACHE/chat-$ID.files.txt"
    [ $shot = 1 ] && c "It also wants a screenshot: after pasting, press s."
  elif [ $shot = 1 ]; then
    shot_to_clip
  elif [ -n "$xs" ]; then
    report "$xs"
  elif grep -q "Done:" <<< "$out"; then
    if grep -q "^Next: run  rice apply" <<< "$out" && [ -z "$DEV_PID" ]; then
      c "This change needs the rice applied: press a."
    fi
    ok "Done: look at LARP. Tell the chat what you see, or press s for a screenshot to paste."
  fi
  # A long chat uses up a free plan's allowance fast (every message re-reads the whole chat) and
  # the model starts forgetting the rules: a new chat with the current files is cheaper
  if [ $ANSWERS -ge 12 ] || [ $SIZE -ge 150000 ]; then
    c "This chat is getting long ($ANSWERS answers): press n to go on in a new chat (cheaper on a free plan, and the AI keeps the rules)."
    ANSWERS=0; SIZE=0
  fi
}

# --- rice dev in the background ----------------------------------------------------------------
DEV_PID=""
start_dev() {
  if pgrep -f "extensions/ricing/dev.sh $D\$" >/dev/null 2>&1; then c "rice dev $ID is already running: changes show at once."; return; fi
  if ! hypr_env; then bad "LARP's desktop is not running: open LARP to see the changes live (then: rice dev $ID)."; return; fi
  local from=""; [ "$E" != "$D" ] && from=$E
  WSLD_DEV_FROM="$from" setsid bash "$WSLD_ROOT/extensions/ricing/dev.sh" "$D" > "$CACHE/chat-$ID.dev.log" 2>&1 &
  DEV_PID=$!
  c "rice dev $ID started (log: $CACHE/chat-$ID.dev.log): every change shows at once."
}
WATCH_PID=""
cleanup() {
  [ -n "$DEV_PID" ] && kill -- -"$DEV_PID" 2>/dev/null
  [ -n "$WATCH_PID" ] && kill "$WATCH_PID" 2>/dev/null
  stty echo 2>/dev/null
}
trap cleanup EXIT
trap 'exit 0' INT TERM

keys() {
  echo "  Keys:  s screenshot to paste · i add the image you copied · o open the rice folder in Windows"
  echo "         r report of errors · u undo the last answer · a rice apply · f resync this chat"
  echo "         n message for a NEW chat (keeps what was done) · h help · q quit"
}

# --- your images ---------------------------------------------------------------------------------
IMGS=(); SKIP_IMG=0
add_images() { # key i: the images copied last go into assets/wallpapers/, and the chat is told
  [ ${#IMGS[@]} -gt 0 ] || { bad "No image copied. Copy one first: Ctrl+C on an image file in the Windows Explorer, or right-click › Copy image in a browser (or drop files in the folder key o opens, then press f)."; return; }
  local f out saved=() name
  for f in "${IMGS[@]}"; do
    name=""; case "$f" in *larp-chat-image-*) name="pasted-$(date +%Y%m%d-%H%M%S)-$RANDOM.png" ;; esac
    out=$(python3 "$KIT" get "$E" "$f" "assets/wallpapers/$name" 2>&1)
    if grep -q '^Saved ' <<< "$out"; then
      saved+=("$(sed -n 's/^Saved \(.*\)\.$/\1/p' <<< "$out" | head -n 1)"); ok "$(head -n 1 <<< "$out")"
    else bad "$f: $out"; fi
  done
  IMGS=()
  [ ${#saved[@]} -gt 0 ] || return
  { echo "I added images to the rice $ID (you do not have to download them):"
    printf '  %s\n' "${saved[@]}"
    echo "Each image needs a [[credits]] entry in rice.toml (author, license, source): ask me who made it"
    echo "and its license if I do not say it below, never guess. Then use it as I say:"
    echo; echo "(write here what to do with it, e.g. make it the wallpaper and take the colors from it)"; } > "$CACHE/chat-$ID.images.txt"
  send "A note about the images for the chat" "$CACHE/chat-$ID.images.txt"
  c "Before sending, replace its last line by what the AI should do with the images (and who made them)."
}

# --- start -----------------------------------------------------------------------------------------
echo
ok "rice chat $ID — make your rice with any AI chat (claude.ai, ChatGPT, Gemini, Le Chat…)"
start_dev
if [ ${#IDEA[@]} -eq 0 ] && [ -s "$HIST" ]; then      # coming back to this rice: go on from last time
  first_message --new || exit 1; c "The first message says what was done in your last chats ($(wc -l < "$HIST") answers)."
else
  [ -s "$HIST" ] && mv -f "$HIST" "$HIST.old"          # a new idea: a new story
  first_message || exit 1
fi
send "The first message" "$OUT"
[ ${#IDEA[@]} -gt 0 ] || c "Replace its last line, (write it here), by your idea before sending."
IDEA=()      # a new chat later (key n) says what to do next itself
cat <<EOF
  Then, each time the AI answers: copy its WHOLE answer (the copy button under the message).
  Nothing else to type: this window writes the files, checks them, and puts in the clipboard
  what the AI asked for or what went wrong, ready to paste back.
  The chat gets slow or forgets the rules? Press n and paste in a new chat.
  Your own images: copy one (Ctrl+C on the file in the Explorer), then press i.
EOF
keys

# The clipboard, watched by one PowerShell process: one line each time it changes, T (text),
# F (files copied in the Explorer, | separated) or I (an image, saved as a PNG), then base64
coproc WATCH { powershell.exe -NoProfile -STA -Command '
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing
  Add-Type -Namespace LarpChat -Name Clip -MemberDefinition "[DllImport(`"user32.dll`")] public static extern uint GetClipboardSequenceNumber();"
  function Out64($k, $s) { [Console]::Out.WriteLine($k + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($s))); [Console]::Out.Flush() }
  $seq = 0; $n = 0
  while ($true) {
    $s = [LarpChat.Clip]::GetClipboardSequenceNumber()
    if ($s -ne $seq) {
      try {
        if ([Windows.Forms.Clipboard]::ContainsFileDropList()) {
          Out64 "F" ((@([Windows.Forms.Clipboard]::GetFileDropList()) -join "|"))
        } elseif ([Windows.Forms.Clipboard]::ContainsImage()) {
          $n++; $p = Join-Path $env:TEMP ("larp-chat-image-" + $n + ".png")
          $i = [Windows.Forms.Clipboard]::GetImage(); $i.Save($p, [Drawing.Imaging.ImageFormat]::Png); $i.Dispose()
          Out64 "I" $p
        } elseif ([Windows.Forms.Clipboard]::ContainsText()) {
          Out64 "T" ([Windows.Forms.Clipboard]::GetText())
        }
        $seq = $s
      } catch { }      # the clipboard is busy for a moment: try again next time
    }
    Start-Sleep -Milliseconds 600
  }' 2>/dev/null; }
WATCH_PID=$WATCH_PID
FIRST=1
while true; do
  if IFS= read -r -t 0.3 -u "${WATCH[0]}" line; then
    if [ $FIRST = 1 ]; then FIRST=0; continue; fi      # what was there when we started
    line=${line%$'\r'}; kind=${line:0:1}
    printf '%s' "${line:1}" | base64 -d 2>/dev/null | tr -d '\r' > "$ANS.new"
    if [ "$kind" = I ]; then
      if [ "$SKIP_IMG" = 1 ]; then SKIP_IMG=0; continue; fi
      IMGS=("$(cat "$ANS.new")"); echo; c "Image copied: press i to add it to the rice (assets/wallpapers/)."; continue
    elif [ "$kind" = F ]; then
      IMGS=(); while IFS= read -r -d '|' f; do
        case "${f,,}" in *.jpg|*.jpeg|*.png|*.webp) IMGS+=("$f") ;; esac
      done < <(printf '%s|' "$(cat "$ANS.new")")
      [ ${#IMGS[@]} -gt 0 ] && { echo; c "${#IMGS[@]} image(s) copied: press i to add them to the rice (assets/wallpapers/)."; }
      continue
    fi
    head -c 200 "$ANS.new" | grep -qE '^(You are helping me make a rice|Update for the rice|Here are the files you asked for|Report from LARP|I added images to the rice)' && continue
    if grep -qiE '(\\?=){2,}[[:space:]]*(FILE|EDIT|DELETE|NEED|GET)[[:space:]]*:' "$ANS.new"; then
      mv "$ANS.new" "$ANS"; handle_answer
    elif [ "$(grep -c '^ *```' "$ANS.new")" -ge 2 ] && [ "$(wc -c < "$ANS.new")" -gt 300 ]; then
      echo; bad "You copied code without === FILE / EDIT === lines: nothing written."
      c "  Copy the whole answer with the button UNDER the message. If the AI put the code in a side panel"
      c "  (an artifact), tell it: \"no artifacts: put the files in the message, with the === lines\"."
    fi
  elif [ -n "$WATCH_PID" ] && ! kill -0 "$WATCH_PID" 2>/dev/null; then
    bad "The clipboard watcher stopped: use rice take $ID after copying an answer."; WATCH_PID=""
  fi
  if read -r -s -n 1 -t 0.2 k 2>/dev/null; then
    case "$k" in
      s|S) shot_to_clip ;;
      i|I) add_images ;;
      o|O) explorer.exe "$(wslpath -w "$E")" >/dev/null 2>&1 &
           c "The rice folder is open in Windows: images dropped in assets/wallpapers are used after f (or tell the AI)." ;;
      r|R) report ;;
      u|U) python3 "$KIT" take "$E" "$BK" --undo ;;
      a|A) bash "$WSLD_ROOT/extensions/ricing/rice" apply "$ID" ;;
      f|F) first_message --update && send "The current state of the rice" "$OUT" ;;
      n|N) first_message --new && send "A message for a NEW chat (current files, what was done)" "$OUT"
           c "Paste it in a new chat and say what to do next." ;;
      h|H|'?') keys ;;
      q|Q) ok "Bye. rice shot $ID for its preview, rice check $ID before sharing."; exit 0 ;;
    esac
  fi
done

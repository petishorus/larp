#!/usr/bin/env bash
# =============================================================================
#  rice chat <name> [your idea…] [--full] [--fr|--en] — make a rice with any AI chat in a browser
#  (claude.ai, ChatGPT, Gemini, Le Chat…), with as little copying as possible:
#    - copies the first message for the chat (with your idea) to the Windows clipboard;
#    - keeps rice dev running, so every change shows at once;
#    - watches the clipboard: when you copy the AI's answer, its files are written and checked at
#      once; what the AI asked for (files, the full guide, a screenshot) or the report of a
#      problem is put in the clipboard, ready to paste back with Ctrl+V;
#    - says ONE thing to do at a time, in a "Your turn" box, in French when Windows (or Nakaniwa) is
#      in French (--fr / --en, or RICE_LANG=fr|en, to choose);
#    - an image copied (a file in the Explorer, "Copy image" in a browser): key i adds it to the
#      rice's wallpapers and asks, here, what to do with it and who made it;
#    - keys, pressed alone: s screenshot, i add the copied image, n new chat, u undo, h help, q quit
#      (and o folder, r report, a apply, f resync). Text typed or pasted in this window is ignored
#      (it used to fire a key per letter).
#  --full: the first message carries the whole documentation and every file (big chats only).
#  RICE_CHAT_APP=<folder>: driven by the Make a rice app instead of a terminal: the YOUR TURN box
#  goes to <folder>/todo, the images copied to <folder>/images, and the keys come from the FIFO
#  <folder>/cmd, one per line, with what the terminal would ask after a tab (i<TAB>what<TAB>who,
#  n<TAB>next idea); c copies the last message again.
# =============================================================================
set -uo pipefail
D="$1"; shift                       # the rice folder in the instance
NAKA_ROOT="${NAKA_ROOT:-$HOME/.local/share/nakaniwa}"
# shellcheck disable=SC1091
. "$NAKA_ROOT/extensions/ricing/lib.sh"
MODE=--compact; IDEA=(); LANG_OPT="${RICE_LANG:-}"
for a in "$@"; do case "$a" in --full) MODE="" ;; --fr) LANG_OPT=fr ;; --en) LANG_OPT=en ;; *) IDEA+=("$a") ;; esac; done
ID=$(basename "$D")
E="$D"; [ -f "$D/.from" ] && [ -d "$(cat "$D/.from")" ] && E=$(cat "$D/.from")   # where files are written
CACHE="$HOME/.cache/nakaniwa"; mkdir -p "$CACHE"
BK="$CACHE/take-backup/$(basename "$E")"
OUT="$CACHE/chat-$ID.txt"; ANS="$CACHE/chat-$ID.answer.txt"
HIST="$CACHE/chat-$ID.history.txt"   # one line per answer: what was done, for a new chat (key n)

command -v powershell.exe >/dev/null 2>&1 || { echo "rice chat needs the Windows clipboard (run it in the Nakaniwa instance). Instead: rice ask $ID / rice take $ID"; exit 1; }

# --- language: French when asked, when Nakaniwa is in French, or when Windows (language or formats) is
if [ -z "$LANG_OPT" ]; then
  case "${LANG:-}" in fr*) LANG_OPT=fr ;; esac
  # Windows' display language, or its formats (a French speaker with an English Windows)
  [ -n "$LANG_OPT" ] || case "$(powershell.exe -NoProfile -Command '(Get-UICulture).Name; (Get-Culture).Name' 2>/dev/null | tr -d '\r' | tr '\n' ' ')" in
    *fr-*|fr\ *) LANG_OPT=fr ;; *) LANG_OPT=en ;; esac
fi
FR=0; [ "${LANG_OPT:0:2}" = fr ] && FR=1
export RICE_LANG=$LANG_OPT           # ricekit: the AI talks to you in that language
T() { if [ $FR = 1 ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }   # T <english> <french>
APP="${RICE_CHAT_APP:-}"            # the Make a rice app drives this chat (no terminal)
# K <key> <english button> <french button>: how to ask for that action, here or in the app
K() { if [ -n "$APP" ]; then T "the $2 button" "le bouton $3"; else T "press $1 here" "appuie sur $1 ici"; fi; }

c()    { printf '\033[1;36m[chat]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[chat]\033[0m %s\n' "$*"; }
bad()  { printf '\033[1;33m[chat]\033[0m %s\n' "$*"; }
todo() { # todo <line>…: the one thing to do now, in a box that stands out
  echo; printf '\033[1;45;97m %s \033[0m\n' "$(T 'YOUR TURN' 'À TOI')"
  local l; for l in "$@"; do printf '\033[1m  %s\033[0m\n' "$l"; done; echo
  [ -n "$APP" ] && { printf '%s\n' "$@" > "$APP/todo.new"; mv -f "$APP/todo.new" "$APP/todo"; }
  return 0
}
PASTE=$(T "In the chat: click in the message box, Ctrl+V, then Enter." \
          "Dans le chat : clique dans la zone de message, Ctrl+V, puis Entrée.")
COPY=$(T "When the AI has finished writing, click Copy under its answer (the icon under the message)." \
         "Quand l'IA a fini d'écrire, clique sur Copier sous sa réponse (l'icône sous le message).")
NOPASTE=$(T "Nothing to paste here: this window reads what you copy by itself." \
            "Rien à coller ici : cette fenêtre lit toute seule ce que tu copies.")

# --- the terminal: single keys only; typed or pasted text is ignored --------------------------------
TTY=0; [ -t 0 ] && TTY=1
quiet() { [ $TTY = 1 ] && stty -echo 2>/dev/null; }
drain() { local x; while read -r -s -n 1 -t 0.05 x; do :; done; }
ARGS=()                              # app mode: what the app sent with the key, for ask_line
ask_line() { # ask_line <question> [n]: a line typed here (empty: Enter alone); the app's n-th answer
  if [ -n "$APP" ]; then printf '%s' "${ARGS[${2:-0}]:-}"; return; fi
  local r; drain; [ $TTY = 1 ] && stty echo 2>/dev/null
  printf '\033[1;36m[chat]\033[0m \033[1m%s\033[0m\n> ' "$1" >&2
  IFS= read -r r; quiet; printf '%s' "$r"
}
KEY=""
read_key() { # sets KEY to a key pressed alone; returns 1 when nothing was pressed
  local k x extra=""; KEY=""
  if [ -n "$APP" ]; then          # one line from the app: the key, then its answers after tabs
    local line; IFS= read -r -t 0.2 -u 9 line || return 1
    IFS=$'\t' read -r -a ARGS <<< "$line"; KEY=${ARGS[0]:-}; ARGS=("${ARGS[@]:1}")
    [ -n "$KEY" ]; return
  fi
  read -r -s -n 1 -t 0.2 k 2>/dev/null || return 1
  # what follows within 0.6 s: a key pressed alone is followed by nothing (or Enter);
  # a paste, or a sentence typed here by mistake, by many characters
  while read -r -s -n 1 -t 0.6 x 2>/dev/null; do extra+="${x:-.}"; [ ${#extra} -gt 200000 ] && { drain; break; }; done
  extra=${extra//./}
  if [ -z "$k" ] && [ -z "$extra" ]; then return 1; fi        # Enter alone
  if [ -n "$extra" ] || [ "$k" = $'\e' ]; then
    echo; bad "$(T "This window does not read text: write to the AI in the chat." \
                   "Cette fenêtre ne lit pas le texte : écris à l'IA dans le chat.")"
    c "$NOPASTE"; c "$(T "Keys work pressed alone (h: the list)." "Les touches marchent seules (h : la liste).")"
    return 1
  fi
  KEY=$k
}

# --- Windows clipboard -------------------------------------------------------------------------
to_clip() { # to_clip <file>: text to the clipboard
  powershell.exe -NoProfile -Command "Get-Content -Raw -Encoding UTF8 -LiteralPath '$(wslpath -w "$1")' | Set-Clipboard" >/dev/null 2>&1
}
WINTMP=$(wslpath "$(cd /mnt/c 2>/dev/null && cmd.exe /u /c 'echo %TEMP%' 2>/dev/null | iconv -f UTF-16LE -t UTF-8 | tr -d '\r')" 2>/dev/null)
[ -d "$WINTMP" ] || WINTMP=$CACHE
SKIP_UNTIL=0     # our own screenshot comes back from the clipboard watcher: not an image to add
shot_to_clip() { # a screenshot of the Nakaniwa desktop, as an image in the clipboard
  local i f="$WINTMP/naka-chat-shot.png"
  hypr_env || { bad "$(T "Nakaniwa's desktop is not running: open Nakaniwa first." "Le bureau de Nakaniwa n'est pas ouvert : ouvre Nakaniwa d'abord.")"; return 1; }
  command -v grim >/dev/null || { bad "grim is missing: sudo pacman -S grim"; return 1; }
  for i in 3 2 1; do printf '\r\033[1;36m[chat]\033[0m %s %s… ' "$(T "screenshot of Nakaniwa in" "capture de Nakaniwa dans")" "$i"; sleep 1; done; echo
  grim "$f" 2>/dev/null || { bad "$(T "grim could not take the screenshot." "grim n'a pas pu faire la capture.")"; return 1; }
  SKIP_UNTIL=$((SECONDS + 8))
  powershell.exe -NoProfile -STA -Command "Add-Type -AssemblyName System.Windows.Forms, System.Drawing; \
    \$i = [System.Drawing.Image]::FromFile('$(wslpath -w "$f")'); [System.Windows.Forms.Clipboard]::SetImage(\$i); \$i.Dispose()" >/dev/null 2>&1 \
    || { bad "$(T "Could not put the image in the clipboard: attach this file in the chat:" "Impossible de copier l'image : joins ce fichier dans le chat :") $(wslpath -w "$f")"; return 1; }
  SKIP_UNTIL=$((SECONDS + 8))
  ok "$(T "Screenshot of Nakaniwa copied." "Capture de Nakaniwa copiée.")"
  todo "1. $PASTE" \
       "   $(T "Before Enter, say what you like and what is wrong." "Avant Entrée, dis ce qui te plaît et ce qui ne va pas.")" \
       "2. $COPY"
}

# --- what goes to the chat ---------------------------------------------------------------------
LAST_SENT=""
send() { # send <what it is> <file> [first step]: to the clipboard, then the one thing to do
  LAST_SENT=$2
  if to_clip "$2"; then
    ok "$1 $(T "copied" "copié") ($(wc -c < "$2") $(T characters caractères))."
    if [ -n "${3:-}" ]; then todo "1. $3" "2. $PASTE" "3. $COPY"; else todo "1. $PASTE" "2. $COPY"; fi
  else bad "$(T "Could not use the clipboard: attach this file in the chat:" "Impossible d'utiliser le presse-papiers : joins ce fichier dans le chat :") $(wslpath -w "$2")"; fi
}
first_message() { # first_message [--update | --new]
  local hist=""; [ "${1:-}" = --new ] && [ -s "$HIST" ] && hist=$(tail -n 40 "$HIST")
  [ "${1:-}" = --new ] && set --
  RICE_IDEA="${IDEA[*]:-}" RICE_HISTORY="$hist" python3 "$KIT" bundle "$E" ${1:-$MODE} > "$OUT" || return 1
}
report() { # report [<x lines>]: what Nakaniwa says now, for the chat
  { echo "Report from Nakaniwa for the rice $ID — please fix what is wrong (same answer format)."
    [ -n "${1:-}" ] && printf '\nWhat the tool said about your last answer:\n%s\n' "$1"
    python3 "$KIT" report "$E"; } > "$CACHE/chat-$ID.report.txt"
  send "$(T "A report of the problems, for the AI," "Un rapport des problèmes, pour l'IA,")" "$CACHE/chat-$ID.report.txt"
}

# --- an answer was copied ------------------------------------------------------------------------
ANSWERS=0; SIZE=0
handle_answer() {
  local out rc needs files=() n shot=0 xs
  ANSWERS=$((ANSWERS + 1)); SIZE=$((SIZE + $(wc -c < "$ANS")))
  echo; c "$(T "Answer copied: writing it into" "Réponse copiée : je l'écris dans") $ID"
  out=$(python3 "$KIT" take "$E" "$BK" "$ANS" 2>&1); rc=$?; echo "$out"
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
    [ $shot = 1 ] && printf '\n(You also asked for a screenshot: I send it in my next message.)\n' >> "$CACHE/chat-$ID.files.txt"
    send "$(T "What the AI asked for" "Ce que l'IA a demandé") (${files[*]})" "$CACHE/chat-$ID.files.txt"
    [ $shot = 1 ] && c "$(T "It also wants a screenshot: once this is sent, $(K s Screenshot Capture)." "Elle veut aussi une capture : une fois ceci envoyé, $(K s Screenshot Capture).")"
  elif [ $shot = 1 ]; then
    c "$(T "The AI wants to see your desktop." "L'IA veut voir ton bureau.")"
    shot_to_clip
  elif [ -n "$xs" ]; then
    bad "$(T "Something went wrong: the AI gets a report to fix it." "Quelque chose n'a pas marché : l'IA reçoit un rapport pour corriger.")"
    report "$xs"
  elif [ $rc = 0 ]; then
    if grep -q "^Next: run  rice apply" <<< "$out" && [ -z "$DEV_PID" ]; then
      c "$(T "This change needs the rice applied: $(K a Apply Appliquer)." "Ce changement demande d'appliquer le rice : $(K a Apply Appliquer).")"
    fi
    if grep -q "Done:" <<< "$out"; then ok "$(T "Done: look at Nakaniwa." "C'est fait : regarde Nakaniwa.")"
    else ok "$(T "Nothing changed: the files were already like that." "Rien n'a changé : les fichiers étaient déjà comme ça.")"; fi
    todo "$(T "Tell the AI in the chat what you see or what to change next, then Enter." \
              "Dis à l'IA, dans le chat, ce que tu vois ou ce qu'il faut changer, puis Entrée.")" \
         "$(T "(or $(K s Screenshot Capture): a screenshot to paste with your words)" "(ou $(K s Screenshot Capture) : une capture à coller avec ton message)")" \
         "$COPY"
  else
    bad "$(T "Nothing was written." "Rien n'a été écrit.")"
    todo "$(T "Copy the WHOLE answer with the Copy button UNDER the message (not the one on a code block)." \
              "Copie TOUTE la réponse avec le bouton Copier SOUS le message (pas celui d'un bloc de code).")" \
         "$(T "Still nothing? $(K r Report Rapport): a report for the AI." "Toujours rien ? $(K r Report Rapport) : un rapport pour l'IA.")"
  fi
  # A long chat uses up a free plan's allowance fast (every message re-reads the whole chat) and
  # the model starts forgetting the rules: a new chat with the current files is cheaper
  if [ $ANSWERS -ge 12 ] || [ $SIZE -ge 150000 ]; then
    c "$(T "This chat is getting long ($ANSWERS answers): when you can, $(K n 'New chat' 'Nouvelle conversation') to go on in a new one (cheaper on a free plan)." \
           "Cette conversation devient longue ($ANSWERS réponses) : quand tu peux, $(K n 'New chat' 'Nouvelle conversation') pour continuer dans une nouvelle (moins cher en gratuit).")"
    ANSWERS=0; SIZE=0
  fi
}

# --- rice dev in the background ----------------------------------------------------------------
DEV_PID=""
start_dev() {
  if pgrep -f "extensions/ricing/dev.sh $D\$" >/dev/null 2>&1; then c "$(T "rice dev $ID is already running: changes show at once." "rice dev $ID tourne déjà : les changements s'affichent tout de suite.")"; return; fi
  if ! hypr_env; then bad "$(T "Nakaniwa's desktop is not running: open Nakaniwa to see the changes live (then: rice dev $ID)." "Le bureau de Nakaniwa n'est pas ouvert : ouvre-le pour voir les changements (puis : rice dev $ID).")"; return; fi
  local from=""; [ "$E" != "$D" ] && from=$E
  NAKA_DEV_FROM="$from" setsid bash "$NAKA_ROOT/extensions/ricing/dev.sh" "$D" > "$CACHE/chat-$ID.dev.log" 2>&1 &
  DEV_PID=$!
  c "$(T "Every change will show on Nakaniwa at once (rice dev)." "Chaque changement s'affichera tout de suite sur Nakaniwa (rice dev).")"
}
WATCH_PID=""
cleanup() {
  [ -n "$APP" ] && rm -f "$APP/todo" "$APP/images" "$APP/pid"
  [ -n "$DEV_PID" ] && kill -- -"$DEV_PID" 2>/dev/null
  [ -n "${WATCH_PID:-}" ] && kill "$WATCH_PID" 2>/dev/null
  # the Windows side of the watcher only notices at the next clipboard change: stop it now
  [ -n "${WATCH_PID:-}" ] && (cd /mnt/c && powershell.exe -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"Name='powershell.exe'\" | Where-Object { \$_.CommandLine -like '*NakaniwaChat*' } | ForEach-Object { Stop-Process -Id \$_.ProcessId -Force }" >/dev/null 2>&1)
  [ $TTY = 1 ] && stty echo 2>/dev/null
}
trap cleanup EXIT
trap 'exit 0' INT TERM

keys_short() {
  printf '\033[2m  %s\033[0m\n' "$(T "Keys here (pressed alone): s screenshot · i add the image you copied · n new chat · u undo · h help · q quit" \
                                     "Touches ici (seules) : s capture · i ajouter l'image copiée · n nouvelle conversation · u annuler · h aide · q quitter")"
}
keys() {
  if [ $FR = 1 ]; then cat <<'K'
  s  une capture de Nakaniwa à coller dans le chat
  i  ajoute au rice l'image que tu as copiée (Ctrl+C sur un fichier, ou « Copier l'image » dans le navigateur)
  n  un message pour une NOUVELLE conversation (garde ce qui a été fait) : quand le chat ralentit ou oublie les règles
  u  annule la dernière réponse de l'IA
  r  un rapport des erreurs, à coller dans le chat
  a  applique le rice (rice apply), quand on te le dit
  f  renvoie l'état actuel du rice dans la même conversation
  o  ouvre le dossier du rice dans Windows
  q  quitter
K
  else cat <<'K'
  s  a screenshot of Nakaniwa to paste in the chat
  i  add the image you copied to the rice (Ctrl+C on a file, or "Copy image" in a browser)
  n  a message for a NEW chat (keeps what was done): when the chat gets slow or forgets the rules
  u  undo the AI's last answer
  r  a report of the errors, to paste in the chat
  a  apply the rice (rice apply), when told to
  f  send the current state of the rice to the same chat
  o  open the rice folder in Windows
  q  quit
K
  fi
}

# --- your images ---------------------------------------------------------------------------------
IMGS=()
app_images() { [ -n "$APP" ] && { printf '%s\n' "${IMGS[@]}" | sed '/^$/d' > "$APP/images"; }; return 0; }
add_images() { # key i: the images copied last go into assets/wallpapers/, then two questions here
  [ ${#IMGS[@]} -gt 0 ] || { bad "$(T "No image copied. Copy one first: Ctrl+C on an image file in the Windows Explorer, or right-click › Copy image in a browser." \
                                       "Aucune image copiée. Copie-en une d'abord : Ctrl+C sur un fichier image dans l'Explorateur, ou clic droit › Copier l'image dans le navigateur.")"; return; }
  local f out saved=() name what who
  for f in "${IMGS[@]}"; do
    name=""; case "$f" in *naka-chat-image-*) name="pasted-$(date +%Y%m%d-%H%M%S)-$RANDOM.png" ;; esac
    out=$(python3 "$KIT" get "$E" "$f" "assets/wallpapers/$name" 2>&1)
    if grep -q '^Saved ' <<< "$out"; then
      saved+=("$(sed -n 's/^Saved \(.*\)\.$/\1/p' <<< "$out" | head -n 1)"); ok "$(head -n 1 <<< "$out")"
    else bad "$f: $out"; fi
  done
  IMGS=(); app_images
  [ ${#saved[@]} -gt 0 ] || return
  what=$(ask_line "$(T "What should the AI do with it? (Enter alone: make it the wallpaper and take the colors from it)" \
                       "Que doit faire l'IA avec ? (Entrée seule : en faire le fond d'écran et prendre ses couleurs)")")
  who=$(ask_line "$(T "Who made it, and where did you find it (a link)? (Enter alone: I do not know)" \
                      "Qui l'a faite, et où l'as-tu trouvée (un lien) ? (Entrée seule : je ne sais pas)")" 1)
  { echo "I added images to the rice $ID (you do not have to download them):"
    printf '  %s\n' "${saved[@]}"
    echo
    echo "What to do with it: ${what:-make it the wallpaper, and choose the rice colors to match it.}"
    if [ -n "$who" ]; then echo "Who made it / where it comes from: $who"
    else echo "I do not know who made it: ask me, never guess (rice.toml needs [[credits]]: author, license, source)."; fi
  } > "$CACHE/chat-$ID.images.txt"
  send "$(T "A note about your image, for the AI," "Un mot sur ton image, pour l'IA,")" "$CACHE/chat-$ID.images.txt"
}

new_chat() { # key n
  local next
  next=$(ask_line "$(T "What should the AI do next? (Enter alone: it asks you)" "Que doit faire l'IA ensuite ? (Entrée seule : elle te le demande)")")
  IDEA=(); [ -n "$next" ] && IDEA=("$next")
  first_message --new || return
  IDEA=()
  send "$(T "A message for a NEW chat (current files, what was done)" "Un message pour une NOUVELLE conversation (fichiers actuels, ce qui a été fait)")" "$OUT" \
       "$(T "Open a NEW chat (claude.ai: New chat, top left)." "Ouvre une NOUVELLE conversation (claude.ai : Nouvelle conversation, en haut à gauche).")"
}

looks_code() { # looks_code <file>: a copied code block (Lua, TOML, CSS, QML, JSON…) rather than prose
  local n code
  n=$(grep -c . "$1"); [ "$n" -ge 2 ] || return 1
  code=$(grep -cE '^[[:space:]]*(--|//|#|\[|\{|\}|[A-Za-z_][A-Za-z0-9_.-]*[[:space:]]*[=:({]|hl\.|local |import |\$)' "$1")
  [ $((code * 10)) -ge $((n * 6)) ] && ! grep -qE '^[^=#/{}-]{160,}$' "$1"
}

# --- start -----------------------------------------------------------------------------------------
if [ -n "$APP" ]; then
  mkdir -p "$APP"; [ -p "$APP/cmd" ] || { rm -f "$APP/cmd"; mkfifo "$APP/cmd"; }
  exec 9<> "$APP/cmd"               # read-write: no end of file when the app closes its side
  echo "$$ $ID" > "$APP/pid"; : > "$APP/images"
fi
quiet
echo
ok "rice chat $ID — $(T "make your rice with an AI chat (claude.ai, ChatGPT, Gemini, Le Chat…)" "fais ton rice avec un chat IA (claude.ai, ChatGPT, Gemini, Le Chat…)")"
start_dev
if [ ${#IDEA[@]} -eq 0 ] && [ -s "$HIST" ]; then      # coming back to this rice: go on from last time
  first_message --new || exit 1; c "$(T "The message says what was done in your last chats" "Le message dit ce qui a été fait dans tes dernières conversations") ($(wc -l < "$HIST"))."
else
  [ -s "$HIST" ] && mv -f "$HIST" "$HIST.old"          # a new idea: a new story
  first_message || exit 1
fi
send "$(T "The first message for the AI" "Le premier message pour l'IA")" "$OUT" \
     "$(T "Open a NEW chat (claude.ai: New chat). The message is long: the chat shows it as an attachment, that is normal." \
          "Ouvre une NOUVELLE conversation (claude.ai : Nouvelle conversation). Le message est long : le chat en fait une pièce jointe, c'est normal.")"
[ -z "$APP" ] && c "$NOPASTE"
IDEA=()      # a new chat later (key n) says what to do next itself
[ -z "$APP" ] && keys_short

# The clipboard, watched by one PowerShell process: one line each time it changes, T (text),
# F (files copied in the Explorer, | separated) or I (an image, saved as a PNG), then base64
coproc WATCH { powershell.exe -NoProfile -STA -Command '
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing
  Add-Type -Namespace NakaniwaChat -Name Clip -MemberDefinition "[DllImport(`"user32.dll`")] public static extern uint GetClipboardSequenceNumber();"
  function Out64($k, $s) { [Console]::Out.WriteLine($k + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($s))); [Console]::Out.Flush() }
  $seq = 0; $n = 0
  while ($true) {
    $s = [NakaniwaChat.Clip]::GetClipboardSequenceNumber()
    if ($s -ne $seq) {
      try {
        if ([Windows.Forms.Clipboard]::ContainsFileDropList()) {
          Out64 "F" ((@([Windows.Forms.Clipboard]::GetFileDropList()) -join "|"))
        } elseif ([Windows.Forms.Clipboard]::ContainsImage()) {
          $n++; $p = Join-Path $env:TEMP ("naka-chat-image-" + $n + ".png")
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
      [ "$SECONDS" -lt "$SKIP_UNTIL" ] && continue      # our own screenshot
      IMGS=("$(cat "$ANS.new")"); app_images; echo; c "$(T "Image copied: $(K i 'Add to the rice' 'Ajouter au rice') to add it." "Image copiée : $(K i 'Add to the rice' 'Ajouter au rice') pour l'ajouter.")"; continue
    elif [ "$kind" = F ]; then
      IMGS=(); while IFS= read -r -d '|' f; do
        case "${f,,}" in *.jpg|*.jpeg|*.png|*.webp) IMGS+=("$f") ;; esac
      done < <(printf '%s|' "$(cat "$ANS.new")")
      app_images
      [ ${#IMGS[@]} -gt 0 ] && { echo; c "${#IMGS[@]} $(T "image(s) copied: $(K i 'Add to the rice' 'Ajouter au rice') to add them." "image(s) copiée(s) : $(K i 'Add to the rice' 'Ajouter au rice') pour les ajouter.")"; }
      continue
    fi
    head -c 200 "$ANS.new" | grep -qE '^(You are helping me make a rice|Update for the rice|Here are the files you asked for|Report from Nakaniwa|I added images to the rice)' && continue
    if grep -qiE '(\\?=){2,}[[:space:]]*(FILE|EDIT|DELETE|NEED|GET)[[:space:]]*:' "$ANS.new"; then
      mv "$ANS.new" "$ANS"; handle_answer
    elif { [ "$(grep -c '^ *```' "$ANS.new")" -ge 2 ] && [ "$(wc -c < "$ANS.new")" -gt 300 ]; } || looks_code "$ANS.new"; then
      echo; bad "$(T "You copied code without === FILE / EDIT === lines (the Copy button of a code block?): nothing written." "Tu as copié du code sans lignes === FILE / EDIT === (le bouton Copier d'un bloc de code ?) : rien n'est écrit.")"
      todo "$(T "Copy the WHOLE answer with the Copy button UNDER the message, not the one on a code block." "Copie TOUTE la réponse avec le bouton Copier SOUS le message, pas celui d'un bloc de code.")" \
           "$(T "If the AI put the code in a side panel (an artifact), tell it:" "Si l'IA a mis le code dans un panneau à côté (un artefact), dis-lui :")" \
           "  \"no artifacts: put the files in the message, with the === lines\""
    elif [ "$(wc -c < "$ANS.new")" -gt 200 ]; then
      echo; c "$(T "Text copied, without files: nothing to write. If the AI asked you something, answer it in the chat." \
                   "Texte copié, sans fichiers : rien à écrire. Si l'IA t'a posé une question, réponds-lui dans le chat.")"
    fi
  elif [ -n "${WATCH_PID:-}" ] && ! kill -0 "$WATCH_PID" 2>/dev/null; then
    bad "$(T "The clipboard watcher stopped: use rice take $ID after copying an answer." "La surveillance du presse-papiers s'est arrêtée : utilise rice take $ID après chaque réponse copiée.")"; WATCH_PID=""
  fi
  if read_key; then
    case "$KEY" in
      s|S) shot_to_clip ;;
      i|I) add_images ;;
      o|O) explorer.exe "$(wslpath -w "$E")" >/dev/null 2>&1 &
           c "$(T "The rice folder is open in Windows: images dropped in assets/wallpapers are sent after f." "Le dossier du rice est ouvert dans Windows : les images déposées dans assets/wallpapers partent avec f.")" ;;
      r|R) report ;;
      u|U) python3 "$KIT" take "$E" "$BK" --undo
           c "$(T "Tell the AI in the chat that you undid its last answer." "Dis à l'IA, dans le chat, que tu as annulé sa dernière réponse.")" ;;
      a|A) bash "$NAKA_ROOT/extensions/ricing/rice" apply "$ID" ;;
      f|F) first_message --update && send "$(T "The current state of the rice" "L'état actuel du rice")" "$OUT" ;;
      c|C) if [ -n "$LAST_SENT" ] && to_clip "$LAST_SENT"; then ok "$(T "Copied again." "Copié à nouveau.")"
           else bad "$(T "Nothing to copy again." "Rien à recopier.")"; fi ;;
      n|N) new_chat ;;
      h|H|'?') keys ;;
      q|Q) ok "$(T "Bye. rice shot $ID for its preview, rice check $ID before sharing." "À plus. rice shot $ID pour son aperçu, rice check $ID avant de le partager.")"; exit 0 ;;
      *) c "$(T "Unknown key (h: the list)." "Touche inconnue (h : la liste).")" ;;
    esac
  fi
done

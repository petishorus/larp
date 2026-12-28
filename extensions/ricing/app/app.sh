#!/usr/bin/env bash
# =============================================================================
#  Make a rice — the app (rice make, the dock, the apps grid, the Nakaniwa menu). A Quickshell window
#  (this folder's shell.qml, Jade & Tide) over this script, as naka-settings does:
#    app.sh [open] [<rice>]       open the window (or bring it back), on that rice
#    app.sh get                   the state as JSON: rices, versions, live mode, the active one
#    app.sh desk                  Claude Desktop: connected | not-connected | absent | unknown
#    app.sh <action> …            what the buttons do (below); their output goes to the activity
#                                 log (~/.cache/nakaniwa/make-a-rice.log) the window shows
#  Without Quickshell, rice make falls back to the rofi dialogs (make.sh). The Python side (state,
#  pictures, credits, wallpaper) is apptool.py.
#  A session = the rice and the AI the user started with (~/.cache/nakaniwa/make-a-rice.session).
#  With a chat in the browser, rice chat runs without a terminal (RICE_CHAT_APP): the window shows
#  its YOUR TURN box, and its buttons send it keys (app.sh chat <key> [answers…]).
#  Images: app.sh pictures lists the newest images of Windows (Pictures, Downloads, Desktop); add,
#  add-many and paste put them into the rice (ricekit get), credit writes its [[credits]], wallpaper uses it.
#  Versions: a copy of the rice's files (tar.gz) in ~/.local/share/nakaniwa-rices/versions/<id>,
#  saved on demand, when a rice is made, before each AI session and before a restore.
# =============================================================================
set -u
# The window alone is drawn by the CPU (open_window), not the programs started from it
unset QT_QUICK_BACKEND
export NAKA_ROOT="${NAKA_ROOT:-$HOME/.local/share/nakaniwa}"
HERE="$NAKA_ROOT/extensions/ricing/app"
RICE="$NAKA_ROOT/extensions/ricing/rice"
USER_RICES="$HOME/.config/nakaniwa/rices"
VERSIONS="$HOME/.local/share/nakaniwa-rices/versions"
CACHE="$HOME/.cache/nakaniwa"
LOG="$CACHE/make-a-rice.log"
PREFS="$HOME/.config/nakaniwa/make-a-rice.env"
SESSION="$CACHE/make-a-rice.session"       # "<id> <ai>": the AI session in progress
PREV="$CACHE/make-a-rice.prev"             # the look on the desktop before the session (I'm done › back to it)
CHAT="$CACHE/make-a-rice-chat"             # rice chat driven by the app (RICE_CHAT_APP)
TOOL="$HERE/apptool.py"
KIT="$NAKA_ROOT/extensions/ricing/ricekit.py"
STAGE="$CACHE/make-a-rice-install"          # a shared rice, fetched and checked, waiting for the user's yes
mkdir -p "$CACHE" "$USER_RICES"
export NAKA_LOG="$LOG"

say() { notify-send -a "Make a rice" "$1" "${2:-}" 2>/dev/null || true; }
log() { printf '%s\n' "$*" >> "$LOG"; }
nocolor() { sed -u 's/\x1b\[[0-9;?]*[A-Za-z]//g; s/\r//g; /is up to date -- skipping$/d; /^there is nothing to do$/d'; }
run_logged() { # run_logged <title> <command…>: its output in the activity log
  log ""; log "── $(date +%H:%M:%S)  $1"; shift
  "$@" 2>&1 | nocolor >> "$LOG"
  local r=${PIPESTATUS[0]}
  [ "$r" = 0 ] || log "   $(T "(failed, code $r)" "(échec, code $r)")"
  return "$r"
}
pref() { grep -m1 "^$1=" "$PREFS" 2>/dev/null | cut -d= -f2-; }
set_pref() { mkdir -p "${PREFS%/*}"; touch "$PREFS"; grep -v "^$1=" "$PREFS" > "$PREFS.new"; printf '%s=%s\n' "$1" "$2" >> "$PREFS.new"; mv "$PREFS.new" "$PREFS"; }

term() { # term <title> <command>: a terminal window running it, which stays open at the end
  local cmd="$2; echo; read -r -p '$(T "Press Enter to close this window." "Appuie sur Entrée pour fermer cette fenêtre.")' _"
  if [ -x "$HOME/.local/bin/naka-run" ]; then setsid "$HOME/.local/bin/naka-run" terminal --title="$1" -e bash -lc "$cmd" >/dev/null 2>&1 < /dev/null &
  elif command -v ghostty >/dev/null; then setsid ghostty --title="$1" -e bash -lc "$cmd" >/dev/null 2>&1 < /dev/null &
  else setsid foot --title "$1" bash -lc "$cmd" >/dev/null 2>&1 < /dev/null & fi
}
windows_open() { (cd /mnt/c && setsid explorer.exe "$1" >/dev/null 2>&1 < /dev/null &) ; }   # a page or folder on Windows
to_windows_clipboard() { # text of stdin into the Windows clipboard
  local f; f=$(mktemp --suffix=.txt); cat > "$f"
  powershell.exe -NoProfile -Command "Get-Content -Raw -Encoding UTF8 -LiteralPath '$(wslpath -w "$f")' | Set-Clipboard" >/dev/null 2>&1
  local r=$?; rm -f "$f"; return $r
}

lang() { # fr or en: the user's choice, else like rice chat (Nakaniwa's LANG, Windows' language or formats)
  local l; l=$(pref lang); [ -n "$l" ] || l=$(pref lang_auto)
  if [ -z "$l" ]; then
    case "${LANG:-}" in fr*) l=fr ;; esac
    [ -n "$l" ] || case "$(cd /mnt/c 2>/dev/null && powershell.exe -NoProfile -Command '(Get-UICulture).Name; (Get-Culture).Name' 2>/dev/null | tr -d '\r' | tr '\n' ' ')" in
      *fr-*) l=fr ;; *) l=en ;; esac
    set_pref lang_auto "$l"
  fi
  echo "$l"
}
lang_cached() { local l; l=$(pref lang); [ -n "$l" ] || l=$(pref lang_auto); echo "${l:-en}"; }
T() { if [ "$(lang_cached)" = fr ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }   # T <english> <french>

own_dir() { # own_dir <id>: the folder of one of the user's rices (fails for built-in ones)
  [[ "${1:-}" =~ ^[a-z0-9][a-z0-9-]{1,30}$ ]] && [ -f "$USER_RICES/$1/rice.toml" ] || { log "$(T "Not one of your rices:" "Pas un de tes rices :") ${1:-?}"; return 1; }
  echo "$USER_RICES/$1"
}
edit_dir() { if [ -f "$1/.from" ] && [ -d "$(cat "$1/.from")" ]; then cat "$1/.from"; else echo "$1"; fi; }
slug() { # a rice id from a name, as the window shows it (été chaud -> ete-chaud)
  python3 -c 'import sys, re, unicodedata as u
s = "".join(c for c in u.normalize("NFD", sys.argv[1].lower()) if not u.combining(c))
s = re.sub(r"[ _]+", "-", s); s = re.sub(r"[^a-z0-9-]", "", s); s = re.sub(r"-+", "-", s).strip("-")
print(s[:31])' "$1"; }
new_rice() { # new_rice <id> [--like <rice>]: rice new, one line in the activity log
  local out; out=$("$RICE" new "$@" 2>&1)
  local r=$?; [ $r = 0 ] && out="$(T "Rice created:" "Rice créé :") $1"
  log ""; log "── $(date +%H:%M:%S)  $(head -1 <<< "$out")"; return $r
}

# --- live mode: rice dev in the background, its output in the activity log --------------------------
dev_pids() { pgrep -f "extensions/ricing/dev.sh $1\$" 2>/dev/null; }
kill_tree() { # parents first: a shell killed after its children prints their whole pipeline ("Terminated …")
  local c kids; kids=$(pgrep -P "$1" 2>/dev/null)
  kill -STOP "$1" 2>/dev/null; kill "$1" 2>/dev/null; kill -CONT "$1" 2>/dev/null
  for c in $kids; do kill_tree "$c"; done
}
live_off_all() { # every rice dev (this app's, rice chat's, one in a terminal)
  local p; for p in $(pgrep -f "extensions/ricing/dev.sh " 2>/dev/null); do kill_tree "$p"; done
}
live_on() { # live_on <id>
  local d; d=$(own_dir "$1") || return 1
  [ -n "$(dev_pids "$d")" ] && return 0
  live_off_all
  log ""; log "── $(date +%H:%M:%S)  $(T "Live preview of $1: every saved change shows at once" "Aperçu en direct de $1 : chaque changement enregistré s'affiche tout de suite")"
  setsid bash -c "bash '$NAKA_ROOT/extensions/ricing/dev.sh' '$d' 2>&1 | sed -u 's/\x1b\[[0-9;?]*[A-Za-z]//g; /is up to date -- skipping\$/d' >> '$LOG'" >/dev/null 2>&1 < /dev/null &
}
live_off() { local d p; d=$(own_dir "$1") || return 1
  for p in $(dev_pids "$d"); do kill_tree "$p"; done
  log "── $(date +%H:%M:%S)  $(T "Live preview of $1 stopped" "Aperçu en direct de $1 arrêté")"; }

# --- versions ---------------------------------------------------------------------------------------
save_version() { # save_version <id> <label>
  local d v label; d=$(own_dir "$1") || return 1; d=$(edit_dir "$d")
  label=$(printf '%s' "${2:-$(T Saved Gardée)}" | tr '/\n\t' '.  ' | cut -c1-60)
  v="$VERSIONS/$1"; mkdir -p "$v"
  local f; f="$v/$(date +%Y%m%d-%H%M%S).tar.gz"
  while [ -e "$f" ]; do sleep 1; f="$v/$(date +%Y%m%d-%H%M%S).tar.gz"; done   # one per second
  tar -czf "$f" -C "$d" --exclude=.git --exclude=.source --exclude=.from . 2>/dev/null || return 1
  printf '%s\n' "$label" > "$f.label"
  # keep the 30 newest
  ls -t "$v"/*.tar.gz 2>/dev/null | tail -n +31 | while read -r f; do rm -f "$f" "$f.label"; done
}
restore_version() { # restore_version <id> <file name>
  local d v f; d=$(own_dir "$1") || return 1; d=$(edit_dir "$d")
  v="$VERSIONS/$1"; f="$v/$(basename "$2")"
  [ -f "$f" ] || { echo "$(T "No such version:" "Version introuvable :") $2"; return 1; }
  save_version "$1" "$(T "Before restoring" "Avant de restaurer") $(cat "$f.label" 2>/dev/null || basename "$f" .tar.gz)"
  find "$d" -mindepth 1 -maxdepth 1 ! -name .git ! -name .source ! -name .from -exec rm -rf {} +
  tar -xzf "$f" -C "$d" && echo "$(T "Restored:" "Restauré :") $(cat "$f.label" 2>/dev/null) ($(basename "$f" .tar.gz))"
  T "The live preview (or Put it on my desktop) shows it." "L'aperçu en direct (ou Le mettre sur mon bureau) le montre."; echo
}

# --- the state, for the window ----------------------------------------------------------------------
get() {
  local live="" p chat=0
  for p in $(pgrep -af "extensions/ricing/dev.sh " 2>/dev/null | sed -n 's|.*extensions/ricing/dev.sh ||p'); do live="$live$(basename "$p") "; done
  [ -f "$CHAT/pid" ] && kill -0 "$(cut -d' ' -f1 "$CHAT/pid")" 2>/dev/null && chat=1
  [ $chat = 1 ] || rm -f "$CHAT/todo" "$CHAT/images" "$CHAT/pid"
  python3 "$TOOL" get "$NAKA_ROOT" "$USER_RICES" "$VERSIONS" "$(cat "$HOME/.config/nakaniwa/current" 2>/dev/null || echo base)" \
    "$live" "$(pref ai)" "$(cat "$NAKA_ROOT/VERSION" 2>/dev/null)" "$(lang)" "$(cat "$SESSION" 2>/dev/null)" "$chat" "$CHAT" "$(cat "$PREV" 2>/dev/null)"
}

open_window() {
  local id="${1:-}"
  command -v qs >/dev/null || exec bash "$NAKA_ROOT/extensions/ricing/make.sh"
  if ! qs ipc -p "$HERE" call makerice open "$id" >/dev/null 2>&1; then
    # drawn by the CPU, as Settings: there in 0.3 s instead of 2 to 4 s (box/desktop/settings.sh)
    QS_APP_ID=naka-make-rice NAKA_MAKE_RICE="$id" QT_QUICK_BACKEND=software setsid qs -n -p "$HERE" >/dev/null 2>&1 < /dev/null &
  fi
}

# --- start working with an AI -----------------------------------------------------------------------
start() { # start <id> <ai> [idea]
  local id="$1" ai="$2" idea="${3:-}" d new=0 s
  d=$(own_dir "$id") || return 1
  set_pref ai "$ai"
  [ -f "$CACHE/make-a-rice.new-$id" ] && { new=1; rm -f "$CACHE/make-a-rice.new-$id"; }
  save_version "$id" "$(T "Before the AI session of" "Avant la session IA du") $(date '+%d/%m %H:%M')"
  stop_session
  local cur; cur=$(cat "$HOME/.config/nakaniwa/current" 2>/dev/null || echo base)
  [ "$cur" = "$id" ] && [ -s "$PREV" ] || echo "$cur" > "$PREV"
  echo "$id $ai" > "$SESSION"
  case "$ai" in
    claude|chatgpt|gemini|lechat|otherchat)
      live_off_all     # rice chat runs its own live preview
      log ""; log "── $(date +%H:%M:%S)  $(T "$id with a chat in the browser: the steps show in Make a rice" "$id avec un chat dans le navigateur : les étapes s'affichent dans Make a rice")"
      mkdir -p "$CHAT"; rm -f "$CHAT/todo" "$CHAT/images"
      local args=("$d"); [ -n "$idea" ] && args+=("$idea"); args+=("--$(lang_cached)")
      RICE_CHAT_APP="$CHAT" setsid bash -c 'bash "$0" "$@" 2>&1 | sed -u "s/\x1b\[[0-9;?]*[A-Za-z]//g; /is up to date -- skipping\$/d" >> "$NAKA_LOG"' \
        "$NAKA_ROOT/extensions/ricing/chat.sh" "${args[@]}" >/dev/null 2>&1 < /dev/null &
      # its first YOUR TURN box: the first message is in the clipboard, then the chat's page opens
      local _i; for _i in $(seq 1 80); do [ -s "$CHAT/todo" ] && break; sleep 0.25; done
      chat_page "$ai" ;;
    desktop)
      if [ "$("$RICE" connect --status 2>/dev/null)" != connected ]; then
        run_logged "$(T "Connecting Claude Desktop to Nakaniwa" "Connexion de Claude Desktop à Nakaniwa")" "$RICE" connect
      fi
      if [ $new = 1 ]; then s="Use nakaniwa: I made the rice $id (a copy of a Nakaniwa look); make it what I describe. ${idea:-Ask me what I want.}"
      else s="Use nakaniwa: go on with my rice $id (read its files first). ${idea:-Ask me what to do next.}"; fi
      live_on "$id"
      printf '%s\n' "$s" > "$CACHE/make-a-rice.first.txt"
      if printf '%s\n' "$s" | to_windows_clipboard; then
        say "$(T "Your first message is in the clipboard" "Ton premier message est dans le presse-papiers")" "$(T "Open Claude Desktop, start a new chat, Ctrl+V, send." "Ouvre Claude Desktop, une nouvelle conversation, Ctrl+V, envoie.")"
        log "── $(date +%H:%M:%S)  $(T "First message for Claude Desktop copied: new chat, Ctrl+V, send" "Premier message pour Claude Desktop copié : nouvelle conversation, Ctrl+V, envoyer")"
      else log "$(T "Say this to Claude Desktop:" "Dis ceci à Claude Desktop :") $s"; fi ;;
    agent)
      live_on "$id"
      s="Read AGENTS.md and RECIPES.md, then: ${idea:-ask me what I want for this rice.}"
      printf '%s\n' "$s" > "$CACHE/make-a-rice.first.txt"; printf '%s\n' "$s" | to_windows_clipboard
      log "── $(date +%H:%M:%S)  $(T "$id with an agent: its first sentence is in the clipboard" "$id avec un agent : sa première phrase est dans le presse-papiers")" ;;
    copy)
      run_logged "$(T "Message for any chat, copied by hand" "Message pour n'importe quel chat, à copier à la main")" "$RICE" ask "$id" ;;
    *) log "$(T "Unknown AI:" "IA inconnue :") $ai"; return 1 ;;
  esac
}

chat_page() {
  [ "$1" = otherchat ] || log "── $(date +%H:%M:%S)  $(T "The chat's page opens in your Windows browser" "La page du chat s'ouvre dans ton navigateur Windows")"
  case "$1" in
  claude) windows_open "https://claude.ai/new" ;;
  chatgpt) windows_open "https://chatgpt.com/" ;;
  gemini) windows_open "https://gemini.google.com/app" ;;
  lechat) windows_open "https://chat.mistral.ai/chat" ;;
esac; }
stop_session() { # the chat process (and its live preview), the session file
  local p=""; [ -f "$CHAT/pid" ] && p=$(cut -d' ' -f1 "$CHAT/pid")
  [ -n "$p" ] && { kill_tree "$p"; (cd /mnt/c && powershell.exe -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"Name='powershell.exe'\" | Where-Object { \$_.CommandLine -like '*NakaniwaChat*' } | ForEach-Object { Stop-Process -Id \$_.ProcessId -Force }" >/dev/null 2>&1); }
  rm -f "$CHAT/todo" "$CHAT/images" "$CHAT/pid" "$SESSION"
}
chat_key() { # chat_key <key> [answers…]: one line into rice chat's FIFO
  [ -p "$CHAT/cmd" ] && [ -f "$CHAT/pid" ] || { log "$(T "The chat helper is not running: press Start again." "L'aide du chat ne tourne pas : appuie de nouveau sur Commencer.")"; return 1; }
  local line="$1" a; shift
  for a in "$@"; do line+=$'\t'"${a//$'\t'/ }"; done
  timeout 3 bash -c 'printf "%s\n" "$1" > "$2"' _ "$line" "$CHAT/cmd"
}

# --- images ------------------------------------------------------------------------------------------
win_home() { # the Windows user folder, as a Linux path (cached)
  local f="$CACHE/win-home" h
  [ -s "$f" ] && [ -d "$(cat "$f")" ] && { cat "$f"; return; }
  h=$(cd /mnt/c && cmd.exe /u /c "echo %USERPROFILE%" 2>/dev/null | iconv -f UTF-16LE -t UTF-8 | tr -d '\r'); [ -n "$h" ] || return 1
  wslpath -u "$h" | tee "$f"
}
asset_dest() { case "${1,,}" in *.ttf|*.otf) echo assets/fonts/ ;; *.svg) echo assets/icons/ ;; *) echo assets/wallpapers/ ;; esac; }
add_asset() { # add_asset <id> <file or https link> [dest]: prints the path in the rice
  local d out; d=$(own_dir "$1") || return 1; d=$(edit_dir "$d")
  out=$(python3 "$NAKA_ROOT/extensions/ricing/ricekit.py" get "$d" "$2" "${3:-$(asset_dest "$2")}" 2>&1)
  if grep -q '^Saved ' <<< "$out"; then
    log "── $(date +%H:%M:%S)  $(head -1 <<< "$out")"
    sed -n 's/^Saved \([^ ]*\) .*/\1/p' <<< "$out" | head -1
  else log "── $(date +%H:%M:%S)  $(T "Could not add $2:" "Impossible d'ajouter $2 :") $out"; return 1; fi
}
browse_assets() { # browse_assets <id>: the Windows file picker (Pictures first, several files), then add them
  # (UTF-8 out of PowerShell: "Capture d'écran.png" would not be found with the console's code page)
  local list f ok=1
  list=$(cd /mnt/c && powershell.exe -NoProfile -STA -Command "[Console]::OutputEncoding = [Text.Encoding]::UTF8; Add-Type -AssemblyName System.Windows.Forms
    Add-Type -Namespace NakaniwaPick -Name W -MemberDefinition \"[DllImport(\`\"user32.dll\`\")] public static extern bool SetForegroundWindow(IntPtr h); [DllImport(\`\"user32.dll\`\")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr e);\"
    \$o = New-Object Windows.Forms.Form; \$o.TopMost = \$true; \$o.ShowInTaskbar = \$false; \$o.Opacity = 0; \$o.Show()
    [NakaniwaPick.W]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero); [NakaniwaPick.W]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero)
    [void][NakaniwaPick.W]::SetForegroundWindow(\$o.Handle); \$o.Activate()
    \$d = New-Object Windows.Forms.OpenFileDialog; \$d.Multiselect = \$true; \$d.Title = '$(T "Pictures and fonts for your rice" "Images et polices pour ton rice")'
    \$d.Filter = '$(T "Pictures and fonts" "Images et polices")|*.jpg;*.jpeg;*.png;*.webp;*.gif;*.svg;*.ttf;*.otf|$(T "All files" "Tous les fichiers")|*.*'
    \$d.InitialDirectory = [Environment]::GetFolderPath('MyPictures')
    if (\$d.ShowDialog(\$o) -eq 'OK') { \$d.FileNames }; \$o.Close()" 2>/dev/null | tr -d '\r')
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    add_asset "$1" "$(wslpath -u "$f")" && ok=0
  done <<< "$list"
  return $ok
}
paste_asset() { # paste_asset <id>: the image, or the image files, of the Windows clipboard
  local list f ok=1
  list=$(cd /mnt/c && powershell.exe -NoProfile -STA -Command "[Console]::OutputEncoding = [Text.Encoding]::UTF8; Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    if ([Windows.Forms.Clipboard]::ContainsFileDropList()) { [Windows.Forms.Clipboard]::GetFileDropList() }
    elseif ([Windows.Forms.Clipboard]::ContainsImage()) { \$p = Join-Path \$env:TEMP ('pasted-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.png')
      \$i = [Windows.Forms.Clipboard]::GetImage(); \$i.Save(\$p, [Drawing.Imaging.ImageFormat]::Png); \$i.Dispose(); \$p }
    elseif ([Windows.Forms.Clipboard]::ContainsText()) { \$t = ([Windows.Forms.Clipboard]::GetText()).Trim(); if (\$t -match '^https://\S+$') { \$t } }" 2>/dev/null | tr -d '\r')
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    case "${f,,}" in https://*|*.jpg|*.jpeg|*.png|*.webp|*.gif|*.svg|*.ttf|*.otf) ;; *) continue ;; esac
    add_asset "$1" "$f" && ok=0
  done <<< "$list"
  [ $ok = 0 ] || log "── $(date +%H:%M:%S)  $(T "Nothing to add: copy an image first (Ctrl+C on a file in the Explorer, or right-click › Copy image in a browser)" "Rien à ajouter : copie d'abord une image (Ctrl+C sur un fichier dans l'Explorateur, ou clic droit › Copier l'image dans un navigateur)")"
  return $ok
}
tell_ai() { # tell_ai <id> <what to do> <path>…: a note for the chat, in the clipboard
  local id="$1" what="$2"; shift 2
  { echo "I added images to the rice $id (you do not have to download them):"
    printf '  %s\n' "$@"
    echo; echo "What to do with them: ${what:-make it the wallpaper, and choose the rice colors to match it.}"
    echo "Their credits are in rice.toml already."; } > "$CACHE/make-a-rice.tell.txt"
  to_windows_clipboard < "$CACHE/make-a-rice.tell.txt" && log "── $(date +%H:%M:%S)  $(T "A note for the AI is in the clipboard: paste it in the chat (Ctrl+V)" "Un mot pour l'IA est dans le presse-papiers : colle-le dans le chat (Ctrl+V)")"
}

act="${1:-open}"; [ $# -gt 0 ] && shift
case "$act" in
  open) open_window "${1:-}" ;;
  get) get ;;
  desk) "$RICE" connect --status 2>/dev/null || echo unknown ;;
  new) # new <name> <from: base | template | a rice id> : prints the id
    id=$(slug "${1:-}")
    [[ "$id" =~ ^[a-z0-9][a-z0-9-]{1,30}$ ]] || { log "$(T "Name: at least 2 letters or digits" "Nom : au moins 2 lettres ou chiffres")"; exit 1; }
    [ -e "$USER_RICES/$id" ] && { log "$(T "You already have a rice called $id" "Tu as déjà un rice nommé $id")"; exit 1; }
    like=(); case "${2:-base}" in template) ;; *) like=(--like "${2:-base}") ;; esac
    new_rice "$id" "${like[@]}" || exit 1
    touch "$CACHE/make-a-rice.new-$id"
    # its name as typed (the folder's has no accents or spaces); its description is the one of the
    # rice it was copied from: say what it is now
    case "${2:-base}" in
      template) desc=$(T "My rice, made from the template" "Mon rice, fait à partir d'un modèle vierge") ;;
      *) from=${2:-base}; [ "$from" = base ] && from="Jade & Tide"; desc="$(T "My rice, made from" "Mon rice, fait à partir de") $from" ;;
    esac
    python3 "$TOOL" describe "$USER_RICES/$id/rice.toml" "$desc" "$1"
    save_version "$id" "$(T "As created" "À la création")"
    echo "$id" ;;
  stage) # stage <source> [<id>]: fetch and check a shared rice; the window shows what it holds (JSON)
    log ""; log "── $(date +%H:%M:%S)  $(T "Looking at a shared rice:" "Lecture d'un rice partagé :") ${1:-}"
    python3 "$KIT" stage "${1:-}" "$STAGE" "$USER_RICES" ${2:+"$2"} ;;
  install) # install: the rice of "stage", accepted in the window; prints the id it got
    if id=$(python3 "$KIT" install-staged "$STAGE" "$USER_RICES" "$(T "Before the update" "Avant la mise à jour")" 2>> "$LOG"); then
      log "── $(date +%H:%M:%S)  $(T "Installed:" "Installé :") $id"; echo "$id"
    else log "   $(T "It could not be installed" "Il n'a pas pu être installé")"; exit 1; fi ;;
  stage-folder) [ -d "$STAGE/rice" ] && windows_open "$(wslpath -w "$STAGE/rice")" ;;
  unstage) rm -rf "$STAGE" ;;
  apply) run_logged "$(T "Apply" "Appliquer") ${1:-}" "$RICE" apply "${1:-}" ;;
  reset) live_off_all; run_logged "$(T "Back to the default look (Jade & Tide)" "Retour au look par défaut (Jade & Tide)")" "$RICE" reset ;;
  live) if [ "${2:-on}" = on ]; then live_on "${1:-}"; else live_off "${1:-}"; fi ;;
  start) start "${1:-}" "${2:-claude}" "${3:-}" ;;
  connect) run_logged "$(T "Connecting Claude Desktop to Nakaniwa" "Connexion de Claude Desktop à Nakaniwa")" "$RICE" connect ;;
  stop) # stop [back]: end the session; back = put the look of before it on the desktop again
    stop_session; live_off_all; log "── $(date +%H:%M:%S)  $(T "Session ended" "Session terminée")"
    p=$(cat "$PREV" 2>/dev/null); rm -f "$PREV"
    if [ "${1:-}" = back ] && [ -n "$p" ] && [ "$p" != "$(cat "$HOME/.config/nakaniwa/current" 2>/dev/null || echo base)" ]; then
      if [ "$p" = base ]; then run_logged "$(T "Back to the default look (Jade & Tide)" "Retour au look par défaut (Jade & Tide)")" "$RICE" reset
      else run_logged "$(T "Back to" "Retour à") $p" "$RICE" apply "$p"; fi
    fi ;;
  chat) chat_key "$@" ;;
  page) chat_page "${1:-claude}" ;;
  copy-first) [ -s "$CACHE/make-a-rice.first.txt" ] && to_windows_clipboard < "$CACHE/make-a-rice.first.txt" && log "── $(date +%H:%M:%S)  $(T "Copied again: Ctrl+V in the chat" "Copié à nouveau : Ctrl+V dans le chat")" ;;
  claude-app) (cd /mnt/c && setsid cmd.exe /c start "" "claude://" >/dev/null 2>&1 < /dev/null &) ;;
  lang) set_pref lang "${1:-en}" ;;
  lang-detect) lang ;;
  pictures) h=$(win_home) && python3 "$TOOL" pictures "$h" || echo '[]' ;;
  add) add_asset "${1:-}" "${2:-}" "${3:-}" ;;
  add-many) id="${1:-}"; shift; r=1; for f in "$@"; do add_asset "$id" "$f" && r=0; done; exit $r ;;
  paste) paste_asset "${1:-}" ;;
  browse) browse_assets "${1:-}" ;;
  credit) d=$(own_dir "${1:-}") || exit 1; d=$(edit_dir "$d")
    python3 "$TOOL" credit "$d/rice.toml" "${2:-}" "${3:-}" "${4:-}" "${5:-}" && log "── $(date +%H:%M:%S)  $(T "Credits saved for" "Crédits enregistrés pour") ${2:-}" ;;
  wallpaper) d=$(own_dir "${1:-}") || exit 1; d=$(edit_dir "$d")
    python3 "$TOOL" wallpaper "$d/rice.toml" "${2:-}" 2>> "$LOG" || { log "   $(T "rice.toml could not be changed" "rice.toml n'a pas pu être modifié")"; exit 1; }
    log "── $(date +%H:%M:%S)  $(T "Wallpaper of" "Fond d'écran de") $1 : ${2:-}"
    # chosen here on purpose: the one from Settings › Appearance no longer hides it
    if [ -f "$HOME/.config/nakaniwa/full/user-wallpaper.conf" ]; then rm -f "$HOME/.config/nakaniwa/full/user-wallpaper.conf"
      log "   $(T "Your wallpaper from Settings no longer replaces the rices' ones" "Ton fond d'écran des Paramètres ne remplace plus ceux des rices")"; fi
    # on the desktop without the live preview: shown now
    if [ "$(cat "$HOME/.config/nakaniwa/current" 2>/dev/null)" = "$1" ] && [ -z "$(dev_pids "$USER_RICES/$1")" ]; then
      run_logged "$(T "Apply" "Appliquer") $1" "$RICE" apply "$1"; fi ;;
  rice-wallpaper) # the rices' own wallpapers again (forget the one chosen in Settings › Appearance)
    rm -f "$HOME/.config/nakaniwa/full/user-wallpaper.conf"
    bash "$NAKA_ROOT/box/desktop/session.sh" wallpaper >/dev/null 2>&1
    log "── $(date +%H:%M:%S)  $(T "The desktop shows the rice's own wallpaper again" "Le bureau affiche à nouveau le fond d'écran du rice")" ;;
  remove-asset) d=$(own_dir "${1:-}") || exit 1; d=$(edit_dir "$d")
    case "${2:-}" in assets/*) ;; *) exit 1 ;; esac; [[ "$2" == *..* ]] && exit 1
    rm -f "${d:?}/$2"; python3 "$TOOL" uncredit "$d/rice.toml" "$2"; log "── $(date +%H:%M:%S)  $(T "Removed" "Retiré :") $2"
    if grep -q "^path *= *\"$2\"" "$d/rice.toml"; then    # it was the wallpaper: another picture of the rice
      n=$(cd "$d" && find assets -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) | sort | head -1)
      if [ -n "$n" ]; then python3 "$TOOL" wallpaper "$d/rice.toml" "$n" && log "   $(T "The wallpaper is now" "Le fond d'écran est maintenant") $n"
      else log "   $(T "It was the wallpaper: add another picture and press Wallpaper on it" "C'était le fond d'écran : ajoute une autre image et appuie sur Fond d'écran")"; fi
    fi ;;
  tell) tell_ai "$@" ;;
  terminal) d=$(own_dir "${1:-}") || exit 1; term "${1:-} — terminal" "cd $(printf '%q' "$(edit_dir "$d")"); exec bash" ;;
  asset-folder) # asset-folder <id> [assets/<sub>]: that folder in the Windows Explorer (files dropped there show in the app)
    d=$(own_dir "${1:-}") || exit 1; d=$(edit_dir "$d"); sub="${2:-assets/wallpapers}"
    case "$sub" in assets|assets/*) ;; *) exit 1 ;; esac; [[ "$sub" == *..* ]] && exit 1
    mkdir -p "$d/$sub"; windows_open "$(wslpath -w "$d/$sub")"
    log "── $(date +%H:%M:%S)  $(T "Folder open in Windows: drop your files in it, they show here in a few seconds" "Dossier ouvert dans Windows : dépose tes fichiers dedans, ils s'affichent ici en quelques secondes")" ;;
  shot) run_logged "$(T "Preview of" "Aperçu de") ${1:-}" "$RICE" shot "${1:-}" ;;
  check) run_logged "$(T "Check" "Vérification de") ${1:-}" "$RICE" check "${1:-}" ;;
  undo) d=$(own_dir "${1:-}") || exit 1; run_logged "$(T "Undo the AI's last change on" "Annuler le dernier changement de l'IA sur") $1" "$RICE" take "$1" --undo ;;
  save) own_dir "${1:-}" >/dev/null || exit 1; save_version "$1" "${2:-}" && log "── $(date +%H:%M:%S)  $(T "Version saved:" "Version gardée :") ${2:-}" ;;
  restore) run_logged "$(T "Restore a version of" "Restaurer une version de") ${1:-}" restore_version "${1:-}" "${2:-}" ;;
  forget) f="$VERSIONS/${1:-x}/$(basename "${2:-x}")"; [ -f "$f" ] && rm -f "$f" "$f.label" ;;
  duplicate) # duplicate <id> <new name>
    id=$(slug "${2:-}"); [[ "$id" =~ ^[a-z0-9][a-z0-9-]{1,30}$ ]] || { log "$(T "Name: at least 2 letters or digits" "Nom : au moins 2 lettres ou chiffres")"; exit 1; }
    [ -e "$USER_RICES/$id" ] && { log "$(T "You already have a rice called $id" "Tu as déjà un rice nommé $id")"; exit 1; }
    new_rice "$id" --like "${1:-}" && python3 "$TOOL" describe "$USER_RICES/$id/rice.toml" "" "$2" && save_version "$id" "$(T "As copied from" "Copié de") ${1:-}" && echo "$id" ;;
  rename-meta) # rename-meta <id> <display name> <description>
    d=$(own_dir "${1:-}") || exit 1; d=$(edit_dir "$d")
    python3 "$TOOL" describe "$d/rice.toml" "${3:-}" "${2:-}" && log "── $(date +%H:%M:%S)  $(T "Name and description saved" "Nom et description enregistrés")" ;;
  delete)
    d=$(own_dir "${1:-}") || exit 1
    for p in $(dev_pids "$d"); do kill_tree "$p"; done
    [ "$(cut -d' ' -f1 "$SESSION" 2>/dev/null)" = "$1" ] && stop_session
    save_version "$1" "$(T "Before it was deleted" "Avant sa suppression")"
    rm -rf "${USER_RICES:?}/$1"
    log "── $(date +%H:%M:%S)  $(T "Deleted $1 (a copy stays in its versions: make a rice with the same name to find them)" "$1 est supprimé (une copie reste dans ses versions : refais un rice du même nom pour les retrouver)")"
    if [ "$(cat "$HOME/.config/nakaniwa/current" 2>/dev/null)" = "$1" ]; then run_logged "$(T "Back to the default look" "Retour au look par défaut")" "$RICE" reset; fi ;;
  folder) # folder <rice folder> (from get: yours, built in or base)
    d="${1:-}"; case "$d" in "$USER_RICES"/*|"$NAKA_ROOT"/*|/mnt/*) ;; *) exit 1 ;; esac
    [ -d "$d" ] && windows_open "$(wslpath -w "$d")" ;;
  code) d=$(own_dir "${1:-}") || exit 1; setsid code "$(edit_dir "$d")" >/dev/null 2>&1 < /dev/null & ;;
  export) # a copy in Documents\Nakaniwa rices\<id> on Windows, then that folder opens
    d=$(own_dir "${1:-}") || exit 1
    docs=$(cd /mnt/c && powershell.exe -NoProfile -Command "[Console]::OutputEncoding = [Text.Encoding]::UTF8; [Environment]::GetFolderPath('MyDocuments')" 2>/dev/null | tr -d '\r')
    [ -n "$docs" ] || { log "$(T "Could not find your Documents folder on Windows" "Ton dossier Documents de Windows est introuvable")"; exit 1; }
    dst="$(wslpath -u "$docs")/Nakaniwa rices/$1"
    run_logged "$(T "Export $1 to" "Copie de $1 dans") $docs\\Nakaniwa rices\\$1" "$RICE" export "$1" "$dst" && windows_open "$(wslpath -w "$dst")" ;;
  guide) f="$NAKA_ROOT/docs/AI-RICING.md"; [ "${1:-}" = fr ] && f="$NAKA_ROOT/docs/AI-RICING.fr.md"
    windows_open "$(wslpath -w "$f")" ;;
  log-clear) : > "$LOG" ;;
  *) echo "app.sh: unknown action '$act'" >&2; exit 1 ;;
esac

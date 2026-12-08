#!/usr/bin/env bash
# LARP — larp-terminal [ghostty args…]: start Ghostty so that it opens on any PC, and say why when
# it does not. larp-run terminal, the dock's Ghostty icon and the LARP menu go through it.
#   larp-terminal [args…]     Ghostty, in the way that works on this PC (see "modes" below)
#   larp-terminal --report    a readable report for a bug report (also saved as
#                             LARP-terminal-report.txt in the Windows user folder)
#   larp-terminal --reset     forget the mode found for this PC (try the GPU again)
# Why: Ghostty draws with OpenGL 4.3 or newer. In LARP, Mesa reaches the PC's GPU through
# Direct3D 12 (d3d12), and the OpenGL version it offers depends on the GPU and its Windows driver:
# Hyprland needs much less (OpenGL ES 3), so the desktop can show while Ghostty cannot draw and
# quits at once. Modes, chosen once per PC (cached with the versions they were found with):
#   gpu       Ghostty on the GPU (d3d12), the normal case
#   software  Ghostty drawn by the CPU (Mesa llvmpipe, OpenGL 4.5): when d3d12 offers less than
#             OpenGL 4.3, or Ghostty quit at once on the GPU
#   foot      foot (dressed like the rice's Ghostty): when Ghostty quits at once in both
# Each start, Ghostty's messages go to ~/.cache/wsl-desktop/terminal.log (the last 400 lines kept).
set -u
CACHE="$HOME/.cache/wsl-desktop"
LOG="$CACHE/terminal.log"
MODE_FILE="$CACHE/terminal-mode"
mkdir -p "$CACHE"; touch "$LOG"

gl_core() { # gl_core <driver>: the OpenGL core version Mesa offers with that driver, e.g. 4.6
  GALLIUM_DRIVER="$1" eglinfo -B -p surfaceless 2>/dev/null \
    | sed -n 's/^OpenGL core profile version: \([0-9]*\.[0-9]*\).*/\1/p' | head -1
}
gl_renderer() {
  GALLIUM_DRIVER="$1" eglinfo -B -p surfaceless 2>/dev/null \
    | sed -n 's/^OpenGL core profile renderer: //p' | head -1
}
ge43() { # ge43 <version>: true when it is 4.3 or more
  local v=$1
  [ -n "$v" ] || return 1
  awk -v v="$v" 'BEGIN { split(v, a, "."); exit !((a[1] > 4) || (a[1] == 4 && a[2] >= 3)) }'
}
# What the mode depends on: Ghostty's and Mesa's versions and the GPU Mesa uses. One of them
# changes (an update, another GPU chosen in Settings) and the mode is found again.
key() {
  printf '%s|%s|%s\n' "$(pacman -Q ghostty 2>/dev/null | awk '{print $2}')" \
    "$(pacman -Q mesa 2>/dev/null | awk '{print $2}')" "${MESA_D3D12_DEFAULT_ADAPTER_NAME:-default}"
}
log() { printf '%s %s\n' "$(date '+%F %T')" "$*" >> "$LOG"; }
trim_log() { [ "$(wc -l < "$LOG" 2>/dev/null || echo 0)" -gt 600 ] && { tail -400 "$LOG" > "$LOG.new"; mv "$LOG.new" "$LOG"; }; return 0; }
notify() { notify-send -a LARP -i utilities-terminal "$1" "$2" >/dev/null 2>&1 || true; }

report() {
  local d3d soft winhome out
  d3d=$(gl_core d3d12); soft=$(gl_core llvmpipe)
  {
    echo "LARP terminal report — $(date '+%F %T')"
    echo "LARP $(cat "$HOME/.local/share/wsl-desktop/VERSION" 2>/dev/null || echo '?'), packages of $(cat /etc/larp-archive-date 2>/dev/null || echo '?'), kernel $(uname -r)"
    echo "ghostty: $(pacman -Q ghostty 2>/dev/null || echo 'not installed')   foot: $(pacman -Q foot 2>/dev/null || echo 'not installed')   mesa: $(pacman -Q mesa 2>/dev/null | awk '{print $2}')"
    echo "GPU (d3d12): $(gl_renderer d3d12 || true)   OpenGL core: ${d3d:-none}   (Ghostty needs 4.3)"
    echo "CPU drawing (llvmpipe): OpenGL core ${soft:-none}"
    echo "GPU chosen in LARP: $(cat "$HOME/.config/wsl-desktop/full/gpu" 2>/dev/null || echo "Windows' choice")"
    echo "mode: $(cut -d' ' -f1 "$MODE_FILE" 2>/dev/null || echo 'not found yet')   ($(cut -d' ' -f2- "$MODE_FILE" 2>/dev/null))"
    echo "shell: $(getent passwd "$(id -un)" | cut -d: -f7)   groups: $(id -nG)"
    echo "/dev/dri: $(ls -l /dev/dri 2>/dev/null | awk 'NR > 1 { printf "%s %s %s:%s; ", $NF, $1, $3, $4 }')"
    echo "Hyprland running: $(hyprctl instances -j 2>/dev/null | grep -c '"instance"')   locale: $(cat /etc/locale.conf 2>/dev/null)"
    echo "shell start test: $(timeout 10 bash -lic 'echo ok' 2>&1 < /dev/null | tail -3 | tr '\n' ' ')"
    echo
    echo "--- the last starts (~/.cache/wsl-desktop/terminal.log) ---"
    tail -80 "$LOG" 2>/dev/null || echo "(no log: the terminal was never started through larp-terminal)"
    echo
    echo "--- Ghostty in the Hyprland log (~/hyprland.log) ---"
    grep -i 'ghostty' "$HOME/hyprland.log" 2>/dev/null | tail -10
  } > "$CACHE/terminal-report.txt" 2>&1
  cat "$CACHE/terminal-report.txt"
  winhome=$(cd /mnt/c 2>/dev/null && wslpath -u "$(cmd.exe /c 'echo %USERPROFILE%' 2>/dev/null | tr -d '\r')" 2>/dev/null)
  if [ -n "$winhome" ] && [ -d "$winhome" ]; then
    out="$winhome/LARP-terminal-report.txt"
    cp "$CACHE/terminal-report.txt" "$out" 2>/dev/null && echo && echo "Saved for Windows: $(wslpath -w "$out")"
  fi
}

case "${1:-}" in
  --report) report; exit 0 ;;
  --reset) rm -f "$MODE_FILE"; echo "larp-terminal: the mode will be found again at the next start"; exit 0 ;;
esac

# foot's arguments from Ghostty's: -e (the rest is the command), --title=, --working-directory=
foot_args() {
  local a out=()
  while [ $# -gt 0 ]; do
    a=$1; shift
    case "$a" in
      -e) out+=("$@"); break ;;
      --title=*|--working-directory=*) out+=("$a") ;;
      *) ;;   # Ghostty's own options: foot has no such thing
    esac
  done
  printf '%s\0' "${out[@]+"${out[@]}"}"
}
run_foot() {
  local args=()
  mapfile -d '' args < <(foot_args "$@")
  log "start: foot ${args[*]+"${args[*]}"}"
  exec foot "${args[@]+"${args[@]}"}" >> "$LOG" 2>&1
}

# start <mode> [args…]: Ghostty in that mode, in the background, its messages in the log.
# Returns 0 when it is still running after 3 s (or quit with 0 while another Ghostty runs:
# its window went to that one), 1 when it quit at once.
start() {
  local mode=$1; shift
  local env=(GHOSTTY_LOG=stderr)
  [ "$mode" = software ] && env+=(GALLIUM_DRIVER=llvmpipe LIBGL_ALWAYS_SOFTWARE=1 GSK_RENDERER=cairo)
  log "start: ghostty ($mode) $*"
  env "${env[@]}" setsid -w ghostty "$@" >> "$LOG" 2>&1 < /dev/null &
  local pid=$! i
  for i in $(seq 30); do
    sleep 0.1
    kill -0 "$pid" 2>/dev/null && continue
    wait "$pid"; local rc=$?
    if [ "$rc" = 0 ] && pgrep -x ghostty >/dev/null; then log "ghostty ($mode): handed over to the running Ghostty"; return 0; fi
    log "ghostty ($mode): quit after $((i / 10)).$((i % 10)) s with code $rc"
    return 1
  done
  return 0
}

trim_log
command -v ghostty >/dev/null || { log "ghostty is not installed"; run_foot "$@"; }
k=$(key)
mode=""
if [ -f "$MODE_FILE" ] && [ "$(cut -d' ' -f2- "$MODE_FILE")" = "$k" ]; then
  mode=$(cut -d' ' -f1 "$MODE_FILE")
fi
if [ -z "$mode" ]; then
  # First start on this PC (or after an update): does d3d12 give Ghostty its OpenGL 4.3?
  v=$(gl_core "${GALLIUM_DRIVER:-d3d12}")
  if ge43 "$v"; then mode=gpu; else mode=software; fi
  log "first start with $k: the GPU offers OpenGL ${v:-none} → $mode"
  [ "$mode" = software ] && notify "Terminal drawn by the CPU" \
    "This PC's graphics driver offers OpenGL ${v:-none} to Linux, Ghostty needs 4.3: it is drawn by the CPU instead. Updating the GPU driver on Windows may help.
Details: larp-terminal --report"
fi
remember() { echo "$1 $k" > "$MODE_FILE"; }

case "$mode" in
  foot) run_foot "$@" ;;
  gpu)
    if start gpu "$@"; then remember gpu; exit 0; fi
    if start software "$@"; then
      remember software
      notify "Terminal drawn by the CPU" "Ghostty quit at once on the GPU, so it is drawn by the CPU on this PC.
Details: larp-terminal --report"
      exit 0
    fi ;;
  software)
    if start software "$@"; then remember software; exit 0; fi ;;
esac
remember foot
notify "Terminal: foot instead of Ghostty" "Ghostty quit at once on this PC, foot opens instead.
Details: larp-terminal --report (larp-terminal --reset tries Ghostty again)"
run_foot "$@"

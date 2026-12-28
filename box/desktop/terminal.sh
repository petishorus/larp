#!/usr/bin/env bash
# Nakaniwa — naka-terminal [ghostty args…]: start Ghostty so that it opens on any PC, and say why when
# it does not. naka-run terminal, the dock's Ghostty icon and the Nakaniwa menu go through it.
#   naka-terminal [args…]     Ghostty, in the way that works on this PC (see "modes" below)
#   naka-terminal --report    a readable report for a bug report (also saved as
#                             Nakaniwa-terminal-report.txt in the Windows user folder)
#   naka-terminal --reset     forget the mode found for this PC (try the GPU again)
#   naka-terminal --test      try every mode on this PC now and say which works (for a bug report)
#   naka-terminal --use MODE  always use that mode on this PC (gpu, gpu-compat, software, foot)
# Why: Ghostty draws with OpenGL 4.3 or newer. In Nakaniwa, Mesa reaches the PC's GPU through
# Direct3D 12 (d3d12), and the OpenGL version it offers depends on the GPU and its Windows driver:
# Hyprland needs much less (OpenGL ES 3), so the desktop can show while Ghostty cannot draw and
# quits at once. Modes, chosen once per PC (cached with the versions they were found with):
#   gpu       Ghostty on the GPU (d3d12), the normal case
#   gpu-compat  Ghostty on the GPU, older GPUs: d3d12 offers OpenGL 4.2 because the Windows driver
#             lacks a Direct3D 12 feature behind one or two OpenGL 4.3 extensions that Ghostty never
#             uses (on old AMD APUs: GL_ARB_texture_view, which needs "relaxed format casting",
#             D3D12 options 12). Mesa is told to offer 4.3 anyway, for Ghostty only (see
#             compat_env); the start is checked (still running, no OpenGL error in its messages)
#   software  Ghostty drawn by the CPU (Mesa llvmpipe, OpenGL 4.5): when d3d12 offers less, or
#             Ghostty quit at once (or failed to draw) on the GPU. Programs started in that
#             terminal still get the GPU (Ghostty's env= puts GALLIUM_DRIVER back)
#   foot      foot (dressed like the rice's Ghostty): when Ghostty quits at once in both
# Each start, Ghostty's messages go to ~/.cache/nakaniwa/terminal.log (the last 400 lines kept).
set -u
# French or English, as Settings › Region & Language (LANG): t "English" "Français"
case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in fr*) FR=1 ;; *) FR="" ;; esac
t() { if [ -n "$FR" ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
CACHE="$HOME/.cache/nakaniwa"
LOG="$CACHE/terminal.log"
MODE_FILE="$CACHE/terminal-mode"
FORCED_FILE="$CACHE/terminal-mode-forced"
FALLBACK_FILE="$CACHE/terminal-fallback"   # "<time> <desktop session>": the mode came from a failed start
RETRY_AFTER=1800   # a mode taken after a failed start is tried again after 30 min or a new desktop session
MODES="gpu gpu-compat software foot"
mkdir -p "$CACHE"; touch "$LOG"

gl_core() { # gl_core <driver>: the OpenGL core version Mesa offers with that driver, e.g. 4.6
  GALLIUM_DRIVER="$1" eglinfo -B -p surfaceless 2>/dev/null \
    | sed -n 's/^OpenGL core profile version: \([0-9]*\.[0-9]*\).*/\1/p' | head -1
}
gl_renderer() {
  GALLIUM_DRIVER="$1" eglinfo -B -p surfaceless 2>/dev/null \
    | sed -n 's/^OpenGL core profile renderer: //p' | head -1
}
ge() { # ge <version> <minor of 4>: true when the version is 4.<minor> or more
  [ -n "$1" ] || return 1
  awk -v v="$1" -v m="$2" 'BEGIN { split(v, a, "."); exit !((a[1] > 4) || (a[1] == 4 && a[2] >= m)) }'
}
ge43() { ge "$1" 3; }
# The extensions OpenGL 4.3 adds to 4.2. Mesa offers 4.3 only when the driver has all of them.
REQ43="GL_ARB_ES3_compatibility GL_ARB_arrays_of_arrays GL_ARB_clear_buffer_object
  GL_ARB_compute_shader GL_ARB_copy_image GL_ARB_explicit_uniform_location
  GL_ARB_fragment_layer_viewport GL_ARB_framebuffer_no_attachments GL_ARB_internalformat_query2
  GL_ARB_invalidate_subdata GL_ARB_multi_draw_indirect GL_ARB_program_interface_query
  GL_ARB_robust_buffer_access_behavior GL_ARB_shader_image_size GL_ARB_shader_storage_buffer_object
  GL_ARB_stencil_texturing GL_ARB_texture_buffer_range GL_ARB_texture_query_levels
  GL_ARB_texture_storage_multisample GL_ARB_texture_view GL_ARB_vertex_attrib_binding GL_KHR_debug"
# Those of them Ghostty does not use. Mesa d3d12 turns GL_ARB_texture_view on only when the Windows
# driver offers D3D12 "relaxed format casting" (options 12, recent drivers): old AMD APUs on the
# legacy driver branch lack it and get OpenGL 4.2. Ghostty checks the version number, not the
# extensions: with MESA_GL_VERSION_OVERRIDE=4.3 it runs and draws normally on the GPU (tested on
# 8 Dec 2026, Ghostty 1.4.0, Mesa 26.3.1, d3d12 with GL_ARB_texture_view switched off).
UNUSED43="GL_ARB_texture_view GL_ARB_internalformat_query2 GL_ARB_robust_buffer_access_behavior
  GL_ARB_texture_storage_multisample GL_ARB_framebuffer_no_attachments GL_ARB_stencil_texturing
  GL_ARB_copy_image GL_ARB_fragment_layer_viewport GL_ARB_invalidate_subdata
  GL_ARB_texture_query_levels GL_ARB_shader_image_size"
MISSING43=""
missing43() { # the OpenGL 4.3 extensions d3d12 lacks (core profile), on one line (asked once)
  [ -n "$MISSING43" ] && { echo "$MISSING43"; return; }
  local have e out=""
  have=$(GALLIUM_DRIVER=d3d12 eglinfo -p surfaceless 2>/dev/null \
    | awk '/^OpenGL core profile extensions:/ { f = 1; next } f && /^[^ ]/ { f = 0 } f' \
    | grep -o 'GL_[A-Za-z0-9_]*')
  [ -n "$have" ] || { echo "?"; return; }
  for e in $REQ43; do grep -qx "$e" <<< "$have" || out+="$e "; done
  echo "${out% }"
}
compat_ok() { # compat_ok <d3d12 version>: 4.2, and what it lacks for 4.3 is unused by Ghostty
  local e
  ge "$1" 2 || return 1
  MISSING43=$(missing43)
  for e in $MISSING43; do
    case " $(echo $UNUSED43) " in *" $e "*) ;; *) return 1 ;; esac
  done
  return 0
}
# What the mode depends on: Ghostty's and Mesa's versions and the GPU Mesa uses. One of them
# changes (an update, another GPU chosen in Settings) and the mode is found again.
key() {
  printf 'v2|%s|%s|%s\n' "$(pacman -Q ghostty 2>/dev/null | awk '{print $2}')" \
    "$(pacman -Q mesa 2>/dev/null | awk '{print $2}')" "${MESA_D3D12_DEFAULT_ADAPTER_NAME:-default}"
}
log() { printf '%s %s\n' "$(date '+%F %T')" "$*" >> "$LOG"; }
trim_log() { [ "$(wc -l < "$LOG" 2>/dev/null || echo 0)" -gt 600 ] && { tail -400 "$LOG" > "$LOG.new"; mv "$LOG.new" "$LOG"; }; return 0; }
notify() { notify-send -a Nakaniwa -i utilities-terminal "$1" "$2" >/dev/null 2>&1 || true; }

report() {
  local d3d soft winhome out
  d3d=$(gl_core d3d12); soft=$(gl_core llvmpipe)
  {
    echo "Nakaniwa terminal report — $(date '+%F %T')"
    echo "Nakaniwa $(cat "$HOME/.local/share/nakaniwa/VERSION" 2>/dev/null || echo '?'), packages of $(cat /etc/naka-archive-date 2>/dev/null || echo '?'), kernel $(uname -r)"
    echo "ghostty: $(pacman -Q ghostty 2>/dev/null || echo 'not installed')   foot: $(pacman -Q foot 2>/dev/null || echo 'not installed')   mesa: $(pacman -Q mesa 2>/dev/null | awk '{print $2}')"
    echo "GPU (d3d12): $(gl_renderer d3d12 || true)   OpenGL core: ${d3d:-none}   (Ghostty needs 4.3)"
    ge43 "$d3d" || echo "  OpenGL 4.3 extensions d3d12 lacks: $(missing43)   → 4.3 can be forced for Ghostty: $(compat_ok "$d3d" && echo yes || echo no)"
    echo "CPU drawing (llvmpipe): OpenGL core ${soft:-none}"
    echo "GPU chosen in Nakaniwa: $(cat "$HOME/.config/nakaniwa/full/gpu" 2>/dev/null || echo "Windows' choice")"
    echo "mode: $(cut -d' ' -f1 "$MODE_FILE" 2>/dev/null || echo 'not found yet')   ($(cut -d' ' -f2- "$MODE_FILE" 2>/dev/null))$([ -s "$FORCED_FILE" ] && echo "   forced: $(cat "$FORCED_FILE")")$([ -s "$FALLBACK_FILE" ] && echo "   after a failed start, at $(date -d "@$(cut -d' ' -f1 "$FALLBACK_FILE")" '+%F %T' 2>/dev/null)")"
    echo "shell: $(getent passwd "$(id -un)" | cut -d: -f7)   groups: $(id -nG)"
    echo "/dev/dri: $(ls -l /dev/dri 2>/dev/null | awk 'NR > 1 { printf "%s %s %s:%s; ", $NF, $1, $3, $4 }')"
    echo "Hyprland running: $(hyprctl instances -j 2>/dev/null | grep -c '"instance"')   locale: $(cat /etc/locale.conf 2>/dev/null)"
    echo "shell start test: $(timeout 10 bash -lic 'echo ok' 2>&1 < /dev/null | tail -3 | tr '\n' ' ')"
    echo
    echo "--- the last starts (~/.cache/nakaniwa/terminal.log) ---"
    tail -80 "$LOG" 2>/dev/null || echo "(no log: the terminal was never started through naka-terminal)"
    echo
    echo "--- Ghostty in the Hyprland log (~/.cache/nakaniwa/hyprland.log) ---"
    grep -i 'ghostty' "$HOME/.cache/nakaniwa/hyprland.log" 2>/dev/null | tail -10
  } > "$CACHE/terminal-report.txt" 2>&1
  cat "$CACHE/terminal-report.txt"
  winhome=$(cd /mnt/c 2>/dev/null && wslpath -u "$(timeout 5 cmd.exe /u /c 'echo %USERPROFILE%' 2>/dev/null < /dev/null | iconv -f UTF-16LE -t UTF-8 | tr -d '\r')" 2>/dev/null)
  if [ -n "$winhome" ] && [ -d "$winhome" ]; then
    out="$winhome/Nakaniwa-terminal-report.txt"
    cp "$CACHE/terminal-report.txt" "$out" 2>/dev/null && { winout=$(wslpath -w "$out"); echo; echo "Saved for Windows: $winout"; }
  fi
}

case "${1:-}" in
  --report) report; exit 0 ;;
  --reset) rm -f "$MODE_FILE" "$FORCED_FILE" "$FALLBACK_FILE"; echo "naka-terminal: the mode will be found again at the next start"; exit 0 ;;
  --use)
    case " $MODES " in
      *" ${2:-?} "*) echo "$2" > "$FORCED_FILE"; echo "naka-terminal: $2 from now on (naka-terminal --reset to choose again)"; exit 0 ;;
      *) echo "usage: naka-terminal --use <$(echo "$MODES" | tr ' ' '|')>" >&2; exit 2 ;;
    esac ;;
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
  # nothing at all for no argument: printf would still print its format once, an empty argument,
  # and foot would try to run the command "" and quit before showing a window
  [ ${#out[@]} -gt 0 ] && printf '%s\0' "${out[@]}"
  return 0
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
# Ghostty's own failures that leave it running without a window (seen in its messages).
FAILED_RE='failed to create EGL context|surface failed to initialize|OpenGLOutdated|failed to initialize surface'
START_PID=""
start() {
  local mode=$1; shift
  local env=(GHOSTTY_LOG=stderr) opts=()
  case "$mode" in
    gpu-compat) env+=(MESA_GL_VERSION_OVERRIDE=4.3) ;;
    software)
      env+=(GALLIUM_DRIVER=llvmpipe LIBGL_ALWAYS_SOFTWARE=1 GSK_RENDERER=cairo)
      # what runs in the terminal keeps the GPU
      opts+=(--env=LIBGL_ALWAYS_SOFTWARE=0)
      [ -n "${GALLIUM_DRIVER:-}" ] && opts+=("--env=GALLIUM_DRIVER=$GALLIUM_DRIVER") ;;
  esac
  log "start: ghostty ($mode) $*"
  local from; from=$(($(wc -l < "$LOG") + 1))
  env "${env[@]}" setsid -w ghostty "${opts[@]+"${opts[@]}"}" "$@" >> "$LOG" 2>&1 < /dev/null &
  local pid=$! i
  START_PID=$pid
  for i in $(seq 30); do
    sleep 0.1
    kill -0 "$pid" 2>/dev/null && continue
    wait "$pid"; local rc=$?
    if [ "$rc" = 0 ] && ! tail -n +"$from" "$LOG" | grep -qE "$FAILED_RE" && pgrep -x ghostty >/dev/null; then
      log "ghostty ($mode): handed over to the running Ghostty"; return 0
    fi
    log "ghostty ($mode): quit after $((i / 10)).$((i % 10)) s with code $rc"
    return 1
  done
  if tail -n +"$from" "$LOG" | grep -qE "$FAILED_RE"; then
    kill "$pid" 2>/dev/null
    log "ghostty ($mode): running but could not draw (see the messages above)"
    return 1
  fi
  return 0
}

# naka-terminal --test: each mode, in a window of its own for about 4 s, then the report
run_test() {
  local v m
  v=$(gl_core d3d12)
  echo "GPU (d3d12): $(gl_renderer d3d12)   OpenGL core: ${v:-none}"
  ge43 "$v" || echo "OpenGL 4.3 extensions it lacks: $(missing43)"
  echo "With 4.3 forced: $(MESA_GL_VERSION_OVERRIDE=4.3 gl_core d3d12)"
  echo "Three short Ghostty windows will open and close: do not type in them."
  for m in gpu gpu-compat software; do
    if start "$m" --gtk-single-instance=false --title="Nakaniwa terminal test: $m"; then
      sleep 1; kill "$START_PID" 2>/dev/null
      log "test: $m works"; echo "  $m: works"
    else
      log "test: $m fails"; echo "  $m: fails"
    fi
  done
  rm -f "$MODE_FILE"
  echo
  report > /dev/null
  echo "Report: $CACHE/terminal-report.txt$( [ -n "${winout:-}" ] && echo " (and $winout)")"
}

trim_log
[ "${1:-}" = --test ] && { run_test; exit 0; }
command -v ghostty >/dev/null || { log "ghostty is not installed"; run_foot "$@"; }
k=$(key)
mode=$(cat "$FORCED_FILE" 2>/dev/null)   # naka-terminal --use
case " $MODES " in *" $mode "*) ;; *) mode="" ;; esac
if [ -n "$mode" ]; then :
elif [ -f "$MODE_FILE" ] && [ "$(cut -d' ' -f2- "$MODE_FILE")" = "$k" ]; then
  mode=$(cut -d' ' -f1 "$MODE_FILE")
  # A mode taken because Ghostty failed once (an update, a rice being applied, a busy GPU…) is not
  # kept forever: the normal mode is tried again after a while or in a new desktop session.
  if [ -s "$FALLBACK_FILE" ]; then
    read -r when sess < "$FALLBACK_FILE"
    if [ $(( $(date +%s) - ${when:-0} )) -ge "$RETRY_AFTER" ] || [ "${sess:-}" != "${HYPRLAND_INSTANCE_SIGNATURE:-none}" ]; then
      log "mode $mode came from a failed start: trying the normal mode again"
      mode=""
    else
      STILL_FALLBACK=1   # keep the mark: a start in that mode must not make it the normal one
    fi
  fi
fi
if [ -z "$mode" ]; then
  # First start on this PC (or after an update): does d3d12 give Ghostty its OpenGL 4.3?
  v=$(gl_core "${GALLIUM_DRIVER:-d3d12}")
  if ge43 "$v"; then mode=gpu; elif compat_ok "$v"; then mode=gpu-compat; else mode=software; fi
  log "first start with $k: the GPU offers OpenGL ${v:-none} → $mode"
  [ "$mode" = gpu-compat ] && log "OpenGL 4.3 forced for Ghostty (d3d12 lacks: $(missing43))"
  [ "$mode" = software ] && notify "$(t "Terminal drawn by the CPU" "Terminal dessiné par le processeur")" \
    "$(t "This PC's graphics driver offers OpenGL ${v:-none} to Linux, Ghostty needs 4.3: it is drawn by the CPU instead. Updating the GPU driver on Windows may help." \
         "Le pilote graphique de ce PC offre OpenGL ${v:-none} à Linux, Ghostty a besoin de 4.3 : il est dessiné par le processeur. Mettre à jour le pilote graphique dans Windows peut aider.")
$(t Details Détails) : naka-terminal --report"
fi
# remember <mode> [fallback]: the mode for the next starts; "fallback" when the normal one failed.
# A start in a mode that is itself a fallback (STILL_FALLBACK) keeps its first time and session.
remember() {
  echo "$1 $k" > "$MODE_FILE"
  if [ -n "${2:-}" ]; then
    [ -n "${STILL_FALLBACK:-}" ] && [ -s "$FALLBACK_FILE" ] && return 0
    echo "$(date +%s) ${HYPRLAND_INSTANCE_SIGNATURE:-none}" > "$FALLBACK_FILE"
  elif [ -z "${STILL_FALLBACK:-}" ]; then
    rm -f "$FALLBACK_FILE"
  fi
}

case "$mode" in
  foot) run_foot "$@" ;;
  gpu|gpu-compat)
    if start "$mode" "$@"; then remember "$mode"; exit 0; fi
    if start software "$@"; then
      remember software fallback
      notify "$(t "Terminal drawn by the CPU" "Terminal dessiné par le processeur")" "$(t "Ghostty quit at once on the GPU, so it is drawn by the CPU on this PC." "Ghostty s'est fermé tout de suite sur la carte graphique : il est dessiné par le processeur sur ce PC.")
$(t Details Détails) : naka-terminal --report"
      exit 0
    fi ;;
  software)
    if start software "$@"; then remember software; exit 0; fi ;;   # keeps a fallback mark (STILL_FALLBACK)
esac
remember foot fallback
notify "$(t "Terminal: foot instead of Ghostty" "Terminal : foot au lieu de Ghostty")" "$(t "Ghostty quit at once on this PC, foot opens instead." "Ghostty s'est fermé tout de suite sur ce PC : foot s'ouvre à sa place.")
$(t Details Détails) : naka-terminal --report ($(t "Ghostty is tried again in 30 min or at the next Nakaniwa start" "Ghostty sera réessayé dans 30 min ou au prochain démarrage de Nakaniwa"))"
run_foot "$@"

#!/bin/sh
# larp-bridge for LARP Full on WSL (installed as ~/.local/bin/larp-bridge by setup-wsl.sh).
# The VM's larp-bridge (legacy/vm/bridge.py) is a TCP channel to "LARP Full.exe"; here the
# window is LarpView.exe and the channel is larp-stream's control connection: a notice written to
# larp-stream's FIFO goes to the window as one line.
#   larp-bridge                         (started by the protected base) nothing to run here
#   larp-bridge notify frame '#0b1230' '#d9dee9' '#d7b46a'   title bar colors of the window
#   larp-bridge notify fullscreen       full screen on / off
#   larp-bridge notify quit             close the window (the desktop keeps running in WSL)
#   larp-bridge clip-set < file | clip-get   the Wayland clipboard, which larp-stream keeps in step
#                                            with Windows' (text)
fifo="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/larp-stream.notify"
case "${1:-}" in
  "") exit 0 ;;
  notify)
    shift
    [ -p "$fifo" ] || { echo "larp-bridge: the LARP Full window is not connected" >&2; exit 1; }
    # A FIFO with no reader would block: larp-stream keeps it open while it runs.
    timeout 2 sh -c 'printf "%s\n" "$2" > "$1"' sh "$fifo" "$*" || { echo "larp-bridge: no answer" >&2; exit 1; }
    echo ok ;;
  clip-set) exec wl-copy ;;
  clip-get) exec wl-paste -n ;;
  *) echo "usage: larp-bridge [notify frame BAR TEXT ACCENT | notify fullscreen | notify quit | clip-set | clip-get]" >&2; exit 2 ;;
esac

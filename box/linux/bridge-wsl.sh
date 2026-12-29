#!/bin/sh
# naka-bridge for Nakaniwa on WSL (installed as ~/.local/bin/naka-bridge by setup-wsl.sh).
# The VM's larp-bridge (legacy/vm/bridge.py) is a TCP channel to "LARP Full.exe"; here the
# window is NakaniwaView.exe and the channel is naka-stream's control connection: a notice written to
# naka-stream's FIFO goes to the window as one line.
#   naka-bridge                         (started by the protected base) nothing to run here
#   naka-bridge notify frame '#0b1230' '#d9dee9' '#d7b46a'   title bar colors of the window
#   naka-bridge notify fullscreen       full screen on / off
#   naka-bridge notify quit             close the window (the desktop keeps running in WSL)
#   naka-bridge clip-set < file | clip-get   the Wayland clipboard, which naka-stream keeps in step
#                                            with Windows' (text)
fifo="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/naka-stream.notify"
case "${1:-}" in
  "") exit 0 ;;
  notify)
    shift
    [ -p "$fifo" ] || { echo "naka-bridge: the Nakaniwa window is not connected" >&2; exit 1; }
    # A FIFO with no reader would block: naka-stream keeps it open while it runs.
    timeout 2 sh -c 'printf "%s\n" "$2" > "$1"' sh "$fifo" "$*" || { echo "naka-bridge: no answer" >&2; exit 1; }
    echo ok ;;
  clip-set) exec wl-copy ;;
  clip-get) exec wl-paste -n ;;
  *) echo "usage: naka-bridge [notify frame BAR TEXT ACCENT | notify fullscreen | notify quit | clip-set | clip-get]" >&2; exit 2 ;;
esac

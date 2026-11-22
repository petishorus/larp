#!/usr/bin/env python3
"""WSL Desktop — controls the desktop window shown by WSLg (an X11 window on WSLg's display).
Usage: wslg-window.py wait | undecorate | fullscreen on|off|toggle | move X Y | size W H
WSLg's window manager has no _NET_CLIENT_LIST, so the window is found by walking the tree.
"""
import os, sys, time
from Xlib import display, X, protocol

TITLE = "WSL Desktop"
d = display.Display(os.environ.get("WSLD_HOST_DISPLAY") or os.environ.get("DISPLAY") or ":0")
root = d.screen().root
A = d.intern_atom


def find():
    stack = [root]
    while stack:
        w = stack.pop()
        try:
            for c in w.query_tree().children:
                n = c.get_full_property(A("_NET_WM_NAME"), 0)
                t = n.value.decode(errors="ignore") if n else (c.get_wm_name() or "")
                if TITLE in str(t):
                    return c
                stack.append(c)
        except Exception:
            pass
    return None


def wait(timeout=10):
    end = time.time() + timeout
    while time.time() < end:
        w = find()
        if w:
            return w
        time.sleep(0.1)
    sys.exit("window not found")


cmd = sys.argv[1] if len(sys.argv) > 1 else "wait"
w = wait()
if cmd == "undecorate":
    # flags=decorations, decorations=0: no title bar from WSLg / Windows
    w.change_property(A("_MOTIF_WM_HINTS"), A("_MOTIF_WM_HINTS"), 32, [2, 0, 0, 0, 0])
elif cmd == "fullscreen":
    action = {"off": 0, "on": 1, "toggle": 2}[sys.argv[2] if len(sys.argv) > 2 else "toggle"]
    ev = protocol.event.ClientMessage(window=w, client_type=A("_NET_WM_STATE"),
                                      data=(32, [action, A("_NET_WM_STATE_FULLSCREEN"), 0, 1, 0]))
    root.send_event(ev, event_mask=X.SubstructureRedirectMask | X.SubstructureNotifyMask)
elif cmd == "move":
    w.configure(x=int(sys.argv[2]), y=int(sys.argv[3]))
elif cmd == "size":
    w.configure(width=int(sys.argv[2]), height=int(sys.argv[3]))
d.flush()

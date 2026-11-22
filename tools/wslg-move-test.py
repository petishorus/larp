#!/usr/bin/env python3
"""Test (temporary): can WSLg move the desktop window when asked from Linux?
Run from a terminal INSIDE the desktop, then within 3 seconds press and HOLD the
left mouse button on the wallpaper and move the mouse: the whole window should follow.
Needs: sudo apt install python3-xlib
"""
import os, time
from Xlib import display, X, protocol

host = os.environ.get("WSLD_HOST_DISPLAY", ":0")
d = display.Display(host)
root = d.screen().root
NET_CLIENT_LIST = d.intern_atom("_NET_CLIENT_LIST")
NAME = d.intern_atom("_NET_WM_NAME")
win = None
for wid in root.get_full_property(NET_CLIENT_LIST, X.AnyPropertyType).value:
    w = d.create_resource_object("window", wid)
    n = w.get_full_property(NAME, 0)
    t = (n.value.decode() if n else (w.get_wm_name() or ""))
    if "WSL Desktop" in str(t):
        win = w
        break
if not win:
    raise SystemExit("WSL Desktop window not found on " + host)

print("Window found. Press and HOLD the left button on the wallpaper now (3 s)...")
time.sleep(3)
p = root.query_pointer()
ev = protocol.event.ClientMessage(
    window=win, client_type=d.intern_atom("_NET_WM_MOVERESIZE"),
    data=(32, [p.root_x, p.root_y, 8, 1, 1]))  # 8 = move, button 1
root.send_event(ev, event_mask=X.SubstructureRedirectMask | X.SubstructureNotifyMask)
d.flush()
print("Move request sent: move the mouse while holding the button.")

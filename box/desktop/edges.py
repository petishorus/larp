#!/usr/bin/env python3
"""LARP Full — larp-edges: drop a window on a screen edge, like on Windows (protected base).

Drag a window (by its title bar, or Super + left mouse) and release the button with the pointer on
the left or right edge of the screen: the window takes that half; on the top edge: maximized.
While the window is held on an edge, a frame shows where it will go (the rice's Quickshell,
"snap" handler: SnapPreview.qml in the base rice).

Hyprland cannot tell its config when a drag ends (the title bars keep their clicks), so this
small daemon reads the left button of the mouse straight from the input devices (the user is in
the "input" group, read only, nothing is grabbed) and asks hyprctl where the window and the
pointer are. On WSL there is no mouse under /dev/input: larp-stream, which feeds the Windows
window's clicks to Hyprland, writes the left button into a FIFO ($XDG_RUNTIME_DIR/larp-buttons)
instead. Started by the base at the start of Hyprland; one copy per session (a lock).
"""
import glob
import json
import os
import select
import socket
import stat
import struct
import subprocess
import sys

EVENT = struct.Struct("llHHi")     # struct input_event: time (2 longs), type, code, value
EV_KEY, BTN_LEFT = 1, 0x110
EDGE = 32                          # px from the edge of the screen that count as "on the edge"
POLL = 0.05                        # s between two looks at a drag, for the preview
SNAP = os.path.expanduser("~/.local/bin/larp-windows")
LOG = os.path.expanduser("~/.cache/wsl-desktop/full/edges.log")


def log(*what):
    """What it saw and did (the last 300 lines): ~/.cache/wsl-desktop/full/edges.log"""
    try:
        os.makedirs(os.path.dirname(LOG), exist_ok=True)
        lines = open(LOG, encoding="utf-8").read().splitlines()[-299:] if os.path.exists(LOG) else []
        lines.append(" ".join(str(w) for w in what))
        with open(LOG, "w", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
    except OSError:
        pass


def hyprctl(*args):
    """hyprctl's answer; through Hyprland's socket when it can (no process per question: the
    preview asks ~20 times a second during a drag), else the hyprctl command."""
    want_json = bool(args) and args[-1] == "-j"
    words = [a for a in args if a != "-j"]
    sig, run = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"), os.environ.get("XDG_RUNTIME_DIR")
    if sig and run:
        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
                s.settimeout(1)
                s.connect(f"{run}/hypr/{sig}/.socket.sock")
                s.sendall((("j/" if want_json else "") + " ".join(words)).encode())
                out = b""
                while True:
                    chunk = s.recv(65536)
                    if not chunk:
                        break
                    out += chunk
            text = out.decode("utf-8", "replace")
            return json.loads(text) if want_json else text
        except (OSError, ValueError):
            pass
    try:
        out = subprocess.run(["hyprctl", *args], capture_output=True, text=True, timeout=2).stdout
        return json.loads(out) if want_json else out
    except (OSError, ValueError, subprocess.SubprocessError):
        return None


def mice():
    """The event devices that have a left button (mice, touchpads, the VMware pointer)."""
    found, block = [], {}
    try:
        text = open("/proc/bus/input/devices", encoding="utf-8", errors="replace").read()
    except OSError:
        return found
    for part in text.split("\n\n"):
        handlers = keybits = ""
        for line in part.splitlines():
            if line.startswith("H: Handlers="):
                handlers = line.split("=", 1)[1]
            elif line.startswith("B: KEY="):
                keybits = line.split("=", 1)[1]
        words = keybits.split()
        if not words:
            continue
        bits = int("".join(w.rjust(16, "0") for w in words), 16)   # the kernel prints 64-bit words
        if not bits >> BTN_LEFT & 1:
            continue
        for h in handlers.split():
            if h.startswith("event"):
                found.append("/dev/input/" + h)
    return found


def window():
    w = hyprctl("activewindow", "-j")
    return w if isinstance(w, dict) and w.get("address") else None


def side_of_pointer(mons=None):
    """(left / right / maxon, screen name) when the pointer is near that edge of its screen (in a
    VM window the pointer stops a little before the edge, hence a margin), or over the bar at the
    top; (None, None) elsewhere."""
    pos = hyprctl("cursorpos")
    mons = mons if mons is not None else hyprctl("monitors", "-j")
    if not pos or not isinstance(mons, list):
        return None, None
    try:
        x, y = (float(v) for v in pos.strip().split(","))
    except ValueError:
        return None, None
    for m in mons:
        s = m.get("scale") or 1
        mx, my, mw, mh = m["x"], m["y"], m["width"] / s, m["height"] / s
        if not (mx <= x < mx + mw and my <= y < my + mh):
            continue
        top = (m.get("reserved") or [0, 0, 0, 0])[1]
        if y <= my + max(top, EDGE):
            return "maxon", m.get("name")
        if x <= mx + EDGE:
            return "left", m.get("name")
        if x >= mx + mw - EDGE - 1:
            return "right", m.get("name")
    return None, None


def preview(side, screen):
    """Show where the window will go (the rice's Quickshell, if it has the "snap" handler)."""
    args = ["qs", "ipc", "call", "snap"] + (["place", side, screen or ""] if side else ["hide"])
    try:
        subprocess.Popen(args, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except OSError:
        pass


def main():
    # One copy: a new Hyprland (Super+M) starts a new one, which replaces the old one (the old one
    # would keep talking to the Hyprland that is gone)
    path = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "larp-edges.pid")
    try:
        old = int(open(path).read().strip() or 0)
        if old and old != os.getpid() and "larp-edges" in open(f"/proc/{old}/cmdline").read():
            os.kill(old, 15)
    except (OSError, ValueError):
        pass
    lock = open(path, "w")
    lock.write(str(os.getpid()))
    lock.flush()
    fds, fifo = [], None
    log("start: devices with a left button:", " ".join(mice()) or "none",
        "| Hyprland:", os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "?"))
    for path in mice():
        try:
            fds.append(os.open(path, os.O_RDONLY | os.O_NONBLOCK))
        except OSError as e:
            log(f"{path}: {e}")
    if not fds:
        # LARP on WSL: no mouse under /dev/input, the clicks come from the Windows window through
        # larp-stream, which writes "1" / "0" for the left button into this FIFO
        fifo = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "larp-buttons")
        try:
            if os.path.exists(fifo) and not stat.S_ISFIFO(os.stat(fifo).st_mode):
                os.remove(fifo)
            if not os.path.exists(fifo):
                os.mkfifo(fifo, 0o600)
            # O_RDWR: the FIFO never reports end-of-file when larp-stream closes it after a click
            fds.append(os.open(fifo, os.O_RDWR | os.O_NONBLOCK))
            log("no mouse under /dev/input: listening to larp-stream on", fifo)
        except OSError as e:
            log(f"{fifo}: {e}")
    if not fds:
        log("no readable mouse (is the user in the 'input' group?)")
        return 1
    start = None     # (address, position) of the active window when the button went down
    mons = None      # the screens, read once per press
    shown = (None, None)
    while True:
        # while the button is down, look ~20 times a second whether a window is being dragged
        # onto an edge (the preview); else sleep until the next click
        ready, _, _ = select.select(fds, [], [], POLL if start else None)
        if not ready and start:
            w = window()
            moving = (w and w.get("floating") and w["address"] == start[0]
                      and tuple(w.get("at") or ()) != start[1])
            now = side_of_pointer(mons) if moving else (None, None)
            if now != shown:
                shown = now
                preview(*now)
            continue
        for fd in ready:
            try:
                data = os.read(fd, EVENT.size * 64)
            except BlockingIOError:
                continue
            except OSError:
                fds.remove(fd)
                continue
            if fifo:
                states = [int(c == ord("1")) for c in data if c in b"01"]
            else:
                states = []
                for i in range(0, len(data) - EVENT.size + 1, EVENT.size):
                    _, _, typ, code, value = EVENT.unpack_from(data, i)
                    if typ == EV_KEY and code == BTN_LEFT and value in (0, 1):
                        states.append(value)
            for value in states:
                if value == 1:                     # pressed
                    w = window()
                    start = (w["address"], tuple(w.get("at") or ())) if w else None
                    mons = hyprctl("monitors", "-j") if start else None
                    log("press", start)
                elif value == 0 and start:         # released: was a floating window moved?
                    w, before = window(), start
                    start = None
                    if shown[0]:
                        shown = (None, None)
                        preview(None, None)
                    now = (w["address"], tuple(w.get("at") or ()), w.get("floating")) if w else None
                    side, _ = side_of_pointer(mons)
                    log("release", now, "edge:", side)
                    if not (w and w.get("floating") and w["address"] == before[0]):
                        continue
                    if tuple(w.get("at") or ()) == before[1]:
                        continue                   # a click, not a drag
                    if side:
                        subprocess.Popen([SNAP, "snap", side])
        if not fds:
            return 1

if __name__ == "__main__":
    sys.exit(main())

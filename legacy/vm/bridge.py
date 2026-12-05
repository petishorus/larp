#!/usr/bin/env python3
"""larp-bridge: fast channel between the LARP Full window (Windows) and the guest.

The window connects over the VM's private NAT network (TCP port 47811, guest address from
vmrun getGuestIPAddress) and keeps the connection open. Each round trip takes milliseconds, where a
vmrun call takes about half a second. Protocol, one line each way:
    size <w> <h>   ->  applied <w>x<h>    give Hyprland this size (rounded to the scale step)
    ping           ->  pong
and from the guest to the window, unasked:
    fullscreen                 toggle the window's full screen (Super+F11 / Alt+F11 in Hyprland)
    frame <bar> <text> <accent>   title bar colors of the window ([window] of the rice; sent again
                               to a window that connects)
    clip <base64>              put this text in the Windows clipboard (rice ask: any size)
    clip-get                   ask for the Windows clipboard; the window answers clip-data <base64>
Guest commands reach the window through the bridge itself:
    larp-bridge notify fullscreen | larp-bridge notify frame '#0b1230' '#d9dee9' '#d7b46a'
    larp-bridge clip-set < file   |   larp-bridge clip-get > file
The size is also stored in guestinfo.larp.size so larp-autofit (the vmrun-based fallback, which
checks it every second) agrees. Started by the protected Hyprland base (linux/full/hyprland.lua). Scale: LARP_SCALE (default 2).
"""
import base64
import os
import re
import socket
import socketserver
import sys
import subprocess
import threading
import time
from fractions import Fraction

PORT = 47811
SCALE = os.environ.get("LARP_SCALE", "2")
STEP = Fraction(round(float(SCALE) * 120), 120).numerator
LOCK = threading.Lock()
CLIENTS = set()           # open connections from the window
CLIENTS_LOCK = threading.Lock()
NOTICES = {"fullscreen": 0, "frame": 3}     # notice -> number of arguments
FRAME = os.path.expanduser("~/.config/wsl-desktop/full/frame.conf")
MONITOR = os.path.expanduser("~/.cache/wsl-desktop/full/monitor.lua")
CLIP = {"data": None}
CLIP_READY = threading.Condition()


def run(*args):
    return subprocess.run(args, capture_output=True, timeout=10).returncode == 0


ANIM_TIMER = None


ANIM_WANTED = True       # what the rice wants: restored after a size change


def animations(on):
    run("hyprctl", "eval", "hl.config({animations={enabled=%s}})" % ("true" if on else "false"))


def animations_now():
    out = subprocess.run(["hyprctl", "getoption", "animations:enabled"], capture_output=True, text=True).stdout
    m = re.search(r"(?:int|bool)\s*:\s*(\w+)", out)
    return m is None or m.group(1) in ("1", "true")


def apply_size(w, h):
    """Animations are off while the size changes (windows would visibly slide and stretch into
    the new layout) and come back 0.6 s after the last change."""
    global ANIM_TIMER, ANIM_WANTED
    rw, rh = w // STEP * STEP, h // STEP * STEP
    if ANIM_TIMER is not None:
        ANIM_TIMER.cancel()
    else:
        ANIM_WANTED = animations_now()
        if ANIM_WANTED:
            animations(False)
    run("vmware-rpctool", f"info-set guestinfo.larp.size {w}x{h}")
    rule = f'hl.monitor({{output="Virtual-1",mode="{rw}x{rh}@60",position="0x0",scale={SCALE}}})'
    ok = run("hyprctl", "eval", rule)
    if ok:   # loaded again by the protected base on every config reload (rice apply / rice dev)
        try:
            os.makedirs(os.path.dirname(MONITOR), exist_ok=True)
            with open(MONITOR, "w") as f:
                f.write(rule + "\n")
        except OSError:
            pass
    # The mode change is applied on Hyprland's next frames, not when hyprctl returns: answer only
    # once the monitor really runs the new mode (the window lifts its snapshot on the answer).
    want = f"{rw}x{rh}@"
    for _ in range(40):
        out = subprocess.run(["hyprctl", "monitors"], capture_output=True, text=True, timeout=5).stdout
        if want in out:
            break
        time.sleep(0.02)
    time.sleep(0.05)
    run("vmware-rpctool", f"info-set guestinfo.larp.applied {w}x{h}")

    def restore():
        global ANIM_TIMER
        with LOCK:
            ANIM_TIMER = None
            if ANIM_WANTED:
                animations(True)
    ANIM_TIMER = threading.Timer(0.6, restore)
    ANIM_TIMER.daemon = True
    ANIM_TIMER.start()
    return ok


class Handler(socketserver.StreamRequestHandler):
    def setup(self):
        super().setup()
        self.wlock = threading.Lock()     # other connections write to the window's one too

    def reply(self, text):
        with self.wlock:
            self.wfile.write((text + "\n").encode())
            self.wfile.flush()

    def handle(self):
        local = self.client_address[0].startswith("127.")
        if not local:
            with CLIENTS_LOCK:
                CLIENTS.add(self)
            try:
                frame = open(FRAME).read().split()
                if len(frame) == 3:
                    self.reply("frame " + " ".join(frame))
            except (OSError, ValueError):
                pass
        try:
            self.serve(local)
        finally:
            with CLIENTS_LOCK:
                CLIENTS.discard(self)

    def serve(self, local):
        for raw in self.rfile:
            parts = raw.decode(errors="replace").split()
            if not parts:
                continue
            if parts[0] == "size" and len(parts) == 3 and parts[1].isdigit() and parts[2].isdigit():
                w, h = int(parts[1]), int(parts[2])
                if w >= 320 and h >= 200:
                    with LOCK:
                        apply_size(w, h)
                    self.reply(f"applied {w}x{h}")
            elif parts[0] == "ping":
                self.reply("pong")
            elif parts[0] == "notify" and local and len(parts) >= 2 and NOTICES.get(parts[1]) == len(parts) - 2:
                if parts[1] == "frame" and not all(re.match(r"^#[0-9a-fA-F]{6}$", c) for c in parts[2:]):
                    self.reply("bad colors"); continue
                self.reply("sent %d" % to_window(" ".join(parts[1:])))
            elif parts[0] == "clip-set" and local and len(parts) == 2:
                self.reply("sent %d" % to_window("clip " + parts[1]))
            elif parts[0] == "clip-get" and local:
                with CLIP_READY:
                    CLIP["data"] = None
                    sent = to_window("clip-get")
                    if sent:
                        CLIP_READY.wait_for(lambda: CLIP["data"] is not None, timeout=5)
                    data = CLIP["data"]
                self.reply("clip-data " + (data if data is not None else "-"))
            elif parts[0] == "clip-data" and not local and len(parts) == 2:
                with CLIP_READY:
                    CLIP["data"] = parts[1]
                    CLIP_READY.notify_all()


def to_window(line):
    """Send a line to every connected LARP Full window; how many got it."""
    with CLIENTS_LOCK:
        targets = list(CLIENTS)
    n = 0
    for c in targets:
        try:
            c.reply(line); n += 1
        except OSError:
            pass
    return n


class Server(socketserver.ThreadingTCPServer):
    allow_reuse_address = True
    daemon_threads = True


def stop_older_instances():
    """A Hyprland restart starts a new bridge; the old one holds the port with a stale session."""
    me = os.getpid()
    out = subprocess.run(["pgrep", "-f", "larp-bridge"], capture_output=True, text=True).stdout
    for pid in out.split():
        if int(pid) != me:
            try:
                os.kill(int(pid), 15)
            except OSError:
                pass


def publish_ip():
    """The window finds the bridge at the guest's address. vmrun getGuestIPAddress learns it only
    when VMware Tools next reports the network (up to about half a minute after boot): the address
    is also put in guestinfo.larp.ip as soon as the guest has one."""
    last = None
    for i in range(10 ** 9):
        out = subprocess.run(["ip", "-4", "-o", "addr", "show", "scope", "global"],
                             capture_output=True, text=True).stdout.split()
        ip = out[out.index("inet") + 1].split("/")[0] if "inet" in out else None
        if ip and ip != last and run("vmware-rpctool", f"info-set guestinfo.larp.ip {ip}"):
            last = ip
        time.sleep(1 if last is None and i < 120 else 30)


def ask(line, timeout=8):
    """One request to the local bridge, its one-line answer."""
    with socket.create_connection(("127.0.0.1", PORT), timeout=timeout) as s:
        s.sendall((line + "\n").encode())
        f = s.makefile("rb")
        return f.readline().decode(errors="replace").strip()


if __name__ == "__main__":
    a = sys.argv[1:]
    if len(a) >= 2 and a[0] == "notify":
        print(ask("notify " + " ".join(a[1:])))
        raise SystemExit(0)
    if a == ["clip-set"]:
        data = base64.b64encode(sys.stdin.buffer.read()).decode()
        r = ask("clip-set " + data)
        raise SystemExit(0 if r.startswith("sent ") and r != "sent 0" else 1)
    if a == ["clip-get"]:
        r = ask("clip-get", timeout=10)
        if not r.startswith("clip-data ") or r == "clip-data -":
            raise SystemExit(1)
        sys.stdout.buffer.write(base64.b64decode(r[10:]))
        raise SystemExit(0)
    stop_older_instances()
    threading.Thread(target=publish_ip, daemon=True).start()
    for attempt in range(20):
        try:
            server = Server(("0.0.0.0", PORT), Handler)
            break
        except OSError:
            time.sleep(0.25)
    else:
        raise SystemExit("larp-bridge: port %d busy" % PORT)
    server.serve_forever()

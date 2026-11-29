#!/usr/bin/env python3
"""larp-bridge: fast channel between the LARP Full window (Windows) and the guest.

The window connects over the VM's private NAT network (TCP port 47811, guest address from
vmrun getGuestIPAddress) and keeps the connection open. Each round trip takes milliseconds, where a
vmrun call takes about half a second. Protocol, one line each way:
    size <w> <h>   ->  applied <w>x<h>    give Hyprland this size (rounded to the scale step)
    ping           ->  pong
and from the guest to the window, unasked:
    fullscreen         toggle the window's full screen (Super+F11 / Alt+F11 in Hyprland)
Guest commands reach the window through the bridge itself: `larp-bridge notify fullscreen`.
The size is also stored in guestinfo.larp.size so larp-autofit (the vmrun-based fallback, which
checks it every second) agrees. Started by hyprland.lua. Scale: LARP_SCALE (default 2).
"""
import os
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
NOTICES = {"fullscreen"}


def run(*args):
    return subprocess.run(args, capture_output=True, timeout=10).returncode == 0


ANIM_TIMER = None


def animations(on):
    run("hyprctl", "eval", "hl.config({animations={enabled=%s}})" % ("true" if on else "false"))


def apply_size(w, h):
    """Animations are off while the size changes (windows would visibly slide and stretch into
    the new layout) and come back 0.6 s after the last change."""
    global ANIM_TIMER
    rw, rh = w // STEP * STEP, h // STEP * STEP
    if ANIM_TIMER is not None:
        ANIM_TIMER.cancel()
    else:
        animations(False)
    run("vmware-rpctool", f"info-set guestinfo.larp.size {w}x{h}")
    rule = f'hl.monitor({{output="Virtual-1",mode="{rw}x{rh}@60",position="0x0",scale={SCALE}}})'
    ok = run("hyprctl", "eval", rule)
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
            animations(True)
    ANIM_TIMER = threading.Timer(0.6, restore)
    ANIM_TIMER.daemon = True
    ANIM_TIMER.start()
    return ok


class Handler(socketserver.StreamRequestHandler):
    def reply(self, text):
        self.wfile.write((text + "\n").encode())
        self.wfile.flush()

    def handle(self):
        local = self.client_address[0].startswith("127.")
        if not local:
            with CLIENTS_LOCK:
                CLIENTS.add(self)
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
            elif parts[0] == "notify" and local and len(parts) == 2 and parts[1] in NOTICES:
                with CLIENTS_LOCK:
                    targets = list(CLIENTS)
                for c in targets:
                    try:
                        c.reply(parts[1])
                    except OSError:
                        pass
                self.reply("sent %d" % len(targets))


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


def notify(what):
    with socket.create_connection(("127.0.0.1", PORT), timeout=2) as s:
        s.sendall(("notify %s\n" % what).encode())
        s.recv(64)


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "notify":
        notify(sys.argv[2])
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

#!/usr/bin/env python3
"""eww: download / upload speed of the main network interface, as JSON."""
import json, os, tempfile, time
rx = tx = 0
for line in open("/proc/net/dev").readlines()[2:]:
    name, data = line.split(":", 1)
    if name.strip() == "lo":
        continue
    v = data.split(); rx += int(v[0]); tx += int(v[8])
now = time.time()
cache = os.path.join(tempfile.gettempdir(), f"eww-net-{os.getuid()}")
try:
    t0, r0, s0 = (float(x) for x in open(cache).read().split())
    dt = max(now - t0, 0.5); down, up = (rx - r0) / dt, (tx - s0) / dt
except (OSError, ValueError):
    down = up = 0
open(cache, "w").write(f"{now} {rx} {tx}")
def h(b):
    for u in ("B/s", "KB/s", "MB/s"):
        if b < 1024: return f"{b:.0f} {u}"
        b /= 1024
    return f"{b:.1f} GB/s"
print(json.dumps({"down": h(max(down, 0)), "up": h(max(up, 0))}))

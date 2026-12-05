#!/usr/bin/env python3
"""eww: system numbers as JSON (cpu %, memory, disk, load, uptime)."""
import json, os, tempfile
st = [int(x) for x in open("/proc/stat").readline().split()[1:]]
idle, total = st[3] + st[4], sum(st)
cache = os.path.join(tempfile.gettempdir(), f"eww-cpu-{os.getuid()}")
try:
    pi, pt = (int(x) for x in open(cache).read().split())
    cpu = round(100 * (1 - (idle - pi) / max(total - pt, 1)))
except (OSError, ValueError):
    cpu = 0
open(cache, "w").write(f"{idle} {total}")
mi = {l.split(":")[0]: int(l.split()[1]) for l in open("/proc/meminfo")}
used = mi["MemTotal"] - mi["MemAvailable"]
fs = os.statvfs("/")
up = int(float(open("/proc/uptime").read().split()[0]))
h, m = divmod(up // 60, 60)
gib = lambda kb: f"{kb / 1048576:.1f} GiB"
print(json.dumps({
    "cpu": max(0, min(cpu, 100)),
    "mem": round(100 * used / mi["MemTotal"]),
    "memused": gib(used), "memtotal": gib(mi["MemTotal"]),
    "disk": round(100 * (1 - fs.f_bavail / fs.f_blocks)),
    "load": open("/proc/loadavg").read().split()[0],
    "up": f"{h // 24}d {h % 24}h {m}m" if h >= 24 else f"{h}h {m:02d}m",
}))

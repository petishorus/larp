#!/usr/bin/env python3
"""eww: static system information as JSON."""
import json, os, platform
osr = dict(l.rstrip().split("=", 1) for l in open("/etc/os-release") if "=" in l)
cpu = next((l.split(":", 1)[1].strip() for l in open("/proc/cpuinfo") if l.startswith("model name")), "-")
print(json.dumps({
    "os": osr.get("PRETTY_NAME", "Linux").strip('"') + " · WSL",
    "kernel": platform.release(),
    "cpu": f"{cpu} ({os.cpu_count()})",
    "host": f"{os.environ.get('USER', '?')}@{platform.node()}",
    "shell": os.path.basename(os.environ.get("SHELL", "sh")),
    "desktop": "XFCE · WSL Desktop · eww",
}))

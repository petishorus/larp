#!/usr/bin/env python3
"""Nakaniwa upstream watch: the body of the "upstream" issue, from tools/arch-build.sh's outputs.

    python3 tools/upstream-report.py <dir with arch-pinned.* and arch-latest.*>  > body.md

State (first line, `<!-- state: … -->`), worst first:
  broken    Nakaniwa as users get it (the pinned Arch) no longer builds: fix first
  blocked   today's Arch breaks Nakaniwa: the pin cannot move until it is fixed
  updates   newer versions upstream, all builds pass: the pin can move (docs/MAINTENANCE.md)
  quiet     nothing new, everything builds (the workflow closes the issue)
Stdlib only.
"""
import os
import re
import sys
from datetime import datetime, timezone


def read(path):
    try:
        with open(path, encoding="utf-8") as f:
            return f.read()
    except OSError:
        return None


def versions(text):
    out = {}
    for line in (text or "").splitlines():
        parts = line.split()
        if len(parts) == 2:
            out[parts[0]] = parts[1]
    return out


def main():
    d = sys.argv[1] if len(sys.argv) > 1 else "out"
    pin_md, new_md = read(os.path.join(d, "arch-pinned.md")), read(os.path.join(d, "arch-latest.md"))
    pin_v = versions(read(os.path.join(d, "arch-pinned.versions")))
    new_v = versions(read(os.path.join(d, "arch-latest.versions")))
    pins = read("distros/arch/pins.env") or ""
    m = re.search(r"^NAKA_ARCHIVE_DATE=(\S+)", pins, re.M)
    date = m.group(1) if m else "?"

    pin_bad = pin_md is None or "❌" in pin_md
    new_bad = new_md is None or "❌" in new_md
    changed = [p for p in new_v if new_v.get(p) != pin_v.get(p)]
    if pin_bad:
        state, title = "broken", f"Nakaniwa no longer builds on its pinned Arch ({date})"
    elif new_bad:
        state, title = "blocked", "today's Arch breaks Nakaniwa: the pin cannot move yet"
    elif changed:
        key = [p for p in ("hyprland", "quickshell", "aquamarine", "mesa") if p in changed]
        state, title = "updates", "new versions upstream (" + ", ".join(
            f"{p} {new_v[p]}" for p in (key or changed[:3])) + ")"
    else:
        state, title = "quiet", "nothing new"

    run = os.environ.get("RUN_URL", "")
    now = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    todo = {
        "broken": "**Fix first**: users who install or update Nakaniwa now get a broken instance. "
                  "See *When the pinned Arch breaks* in docs/MAINTENANCE.md.",
        "blocked": "Today's Arch breaks something below. Fix it on a branch (the aquamarine patch, "
                   "hyprbars, a renamed package…) before moving the pin: docs/MAINTENANCE.md, *Moving the pin*.",
        "updates": "Everything builds on today's Arch. When it is worth it (a monthly rhythm at most), "
                   "move the pin: docs/MAINTENANCE.md, *Moving the pin*.",
        "quiet": "Nothing to do.",
    }[state]
    print(f"<!-- state: {state} -->")
    print(f"<!-- title: {title} -->")
    print("Automatic weekly watch of what Nakaniwa is built on (`.github/workflows/upstream.yml`). "
          "This issue is updated in place; it closes itself when there is nothing new.\n")
    print(f"**State: {state}** — {todo}\n")
    print(f"Pinned archive date: `{date}` · last run: {now}" + (f" · [run]({run})" if run else "") + "\n")
    if pin_v or new_v:
        print("| Package | Pinned | Today | |\n|---|---|---|---|")
        for p in sorted(set(pin_v) | set(new_v)):
            a, b = pin_v.get(p, "?"), new_v.get(p, "?")
            print(f"| {p} | {a} | {b} | {'**new**' if a != b else ''} |")
        print()
    for md, what in ((pin_md, "pinned"), (new_md, "latest")):
        print(md if md else f"### Arch {what}\n\nNo report: the job failed before writing it (see the run).")
        print()


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""larp-ext — the Box's extensions in one LARP instance (extension contract v0, decision 0017 § 6).

  larp-ext list                 the extensions, their version, installed or not, for this distro or not
  larp-ext install <name>…      install (its requirements first), then check what it provides
  larp-ext remove <name>…       remove (refused while an installed extension requires it)
  larp-ext check [name]…        each installed extension's check.sh (default: all installed)
  larp-ext sync [--fresh]       what setup-wsl.sh runs: keep the installed set, or LARP_EXTENSIONS
                                if it is set, or the default ones on a fresh instance (--fresh)

An extension is a folder <name>/ of the extensions folder, with extension.toml (name, version, description,
contract, distros, requires, default, provides) and install.sh, remove.sh, check.sh, run as the
normal user with WSLD_ROOT set. The installed set is kept in ~/.config/wsl-desktop/extensions
(without that file, the extensions whose files are all in place count as installed).
Run inside the instance; `larp ext …` on Windows calls it.
"""
import os
import subprocess
import sys
import tomllib
from pathlib import Path

CONTRACT = 0
HOME = Path.home()
ROOT = Path(os.environ.get("WSLD_ROOT", HOME / ".local/share/wsl-desktop"))
EXT_DIR = Path(os.environ.get("LARP_EXT_DIR", ROOT / "extensions"))
STATE = HOME / ".config/wsl-desktop/extensions"
FIELDS = {"name": str, "version": str, "description": str, "contract": int, "distros": list,
          "requires": list, "default": bool, "provides": list}


def distro():
    if os.environ.get("LARP_DISTRO"):
        return os.environ["LARP_DISTRO"]
    try:
        for line in open("/etc/os-release"):
            if line.startswith("ID="):
                return line[3:].strip().strip('"')
    except OSError:
        pass
    return "unknown"


def load(d):
    """The manifest of the extension folder d, checked; raises ValueError with the reason."""
    f = d / "extension.toml"
    with open(f, "rb") as fh:
        m = tomllib.load(fh)
    for k, t in FIELDS.items():
        if not isinstance(m.get(k), t):
            raise ValueError(f"{f}: '{k}' missing or not a {t.__name__}")
    if m["name"] != d.name:
        raise ValueError(f"{f}: name '{m['name']}' is not the folder's name '{d.name}'")
    if m["contract"] != CONTRACT:
        raise ValueError(f"{f}: contract {m['contract']}, this Box knows contract {CONTRACT}")
    for p in m["provides"]:
        if not isinstance(p, str) or p.startswith("/") or ".." in Path(p).parts:
            raise ValueError(f"{f}: provides '{p}' must be a path inside the home folder")
    for s in ("install.sh", "remove.sh", "check.sh"):
        if not (d / s).is_file():
            raise ValueError(f"{d}: {s} missing")
    return m


def catalog():
    out, bad = {}, []
    if EXT_DIR.is_dir():
        for d in sorted(EXT_DIR.iterdir()):
            if (d / "extension.toml").is_file():
                try:
                    out[d.name] = load(d)
                except (ValueError, tomllib.TOMLDecodeError) as e:
                    bad.append(str(e))
    return out, bad


def installed(cat):
    """The installed set; before the state file existed (Box step 5), what is in place."""
    try:
        return [n for n in STATE.read_text().split() if n]
    except OSError:
        return [n for n, m in cat.items() if m["provides"] and not missing(m)]


def save(names):
    STATE.parent.mkdir(parents=True, exist_ok=True)
    STATE.write_text("".join(n + "\n" for n in names))


def run(name, script):
    env = dict(os.environ, WSLD_ROOT=str(ROOT))
    return subprocess.run(["bash", str(EXT_DIR / name / script)], env=env).returncode == 0


def missing(m):
    return [p for p in m["provides"] if not (HOME / p).exists() and not (HOME / p).is_symlink()]


def install(cat, name, have, seen=()):
    if name in have:
        if not run(name, "install.sh"):          # safe to re-run: picks up a newer copy of the tools
            raise SystemExit(f"{name}: install.sh failed")
        save(have)                               # writes the state file of an older instance
        return
    m = cat.get(name)
    if not m:
        raise SystemExit(f"No extension named {name} (larp-ext list)")
    if distro() not in m["distros"]:
        raise SystemExit(f"{name} is not made for this distro ({distro()}; it supports {', '.join(m['distros'])})")
    for r in m["requires"]:
        if r in seen:
            raise SystemExit(f"{name}: circular requirement on {r}")
        install(cat, r, have, seen + (name,))
    print(f"==> Installing {name} {m['version']}")
    if not run(name, "install.sh"):
        raise SystemExit(f"{name}: install.sh failed")
    if missing(m):
        raise SystemExit(f"{name}: install.sh did not put in place: {', '.join(missing(m))}")
    have.append(name)
    save(have)


def remove(cat, name, have):
    if name not in have:
        print(f"{name} is not installed")
        return
    users = [n for n in have if n != name and name in cat.get(n, {}).get("requires", [])]
    if users:
        raise SystemExit(f"{name} is required by {', '.join(users)}: remove them first")
    print(f"==> Removing {name}")
    if not run(name, "remove.sh"):
        raise SystemExit(f"{name}: remove.sh failed")
    m = cat.get(name)
    left = [p for p in (m["provides"] if m else []) if (HOME / p).exists() or (HOME / p).is_symlink()]
    if left:
        raise SystemExit(f"{name}: remove.sh left behind: {', '.join(left)}")
    have.remove(name)
    save(have)


def check(cat, names):
    good = True
    for n in names:
        m = cat.get(n)
        print(f"extension {n} {m['version'] if m else '(manifest not found)'}")
        if not m:
            good = False
            continue
        for p in missing(m):
            print(f"  FAIL  {p} (installed by the extension) is missing")
            good = False
        good = run(n, "check.sh") and good
    return good


def main(argv):
    sys.stdout.reconfigure(line_buffering=True)   # in order with the scripts it runs
    cmd, args = (argv[0], argv[1:]) if argv else ("help", [])
    cat, bad = catalog()
    for b in bad:
        print(f"  ! {b}", file=sys.stderr)
    have = installed(cat)
    if cmd == "list":
        if not cat:
            print("No extensions found in", EXT_DIR)
        for n, m in cat.items():
            here = "installed" if n in have else ("available" if distro() in m["distros"] else f"not for {distro()}")
            print(f"  {n:<12} {m['version']:<8} {here:<12} {m['description']}")
        return 1 if bad else 0
    if cmd == "install" and args:
        for n in args:
            install(cat, n, have)
        return 0
    if cmd == "remove" and args:
        for n in args:
            remove(cat, n, have)
        return 0
    if cmd == "check":
        names = args or have
        if not names:
            print("extensions: none installed")
        return 0 if check(cat, names) and not bad else 1
    if cmd == "sync":
        env = os.environ.get("LARP_EXTENSIONS")
        if env is not None:
            want = env.replace(",", " ").split()
        elif "--fresh" in args and not STATE.exists():
            want = [n for n, m in cat.items() if m["default"] and distro() in m["distros"]]
        else:
            want = list(have)
        print("Extensions:", " ".join(want) or "none")
        for n in [n for n in have if n not in want]:
            remove(cat, n, have)
        for n in want:
            install(cat, n, have)
        if not have:
            save([])                           # an empty set is a choice: kept by the next sync
        return 0
    print(__doc__.strip().split("\n\n")[1])
    return 0 if cmd in ("help", "-h", "--help") else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

#!/usr/bin/env python3
"""naka-start-menu — Nakaniwa's Linux apps in Windows' Start menu: hidden (the default) or shown.

  naka-start-menu hide      only Nakaniwa itself is in the Start menu; the apps are all in Nakaniwa
  naka-start-menu show      one entry per app, as WSL does for any distro (kept by updates)
  naka-start-menu status    which one, and how many apps
  naka-start-menu sync      what setup-wsl.sh and the pacman hook run: the choice, applied again

WSLg copies every app it finds in /usr/share/applications to the Start menu, where it opens in a
window of its own, outside Nakaniwa. It leaves out the entries with NoDisplay=true, so each of them gets
that line, and a copy without it goes to ~/.local/share/applications, which desktops read first and
WSLg never reads. A file of your own there is left alone (a copy you edit: take its X-Nakaniwa-Kept line
out). "show" takes the lines and the copies away.
Turning WSLg off (.wslconfig) is not an option: it is for all distros, and Nakaniwa's sound goes through it.
"""
import os
import pwd
import subprocess
import sys
from pathlib import Path

GROUP = "[Desktop Entry]"
HIDDEN = ["NoDisplay=true", "X-Nakaniwa-StartMenu=hidden"]   # added to the package's file
KEPT = "X-Nakaniwa-Kept=true"                                # added to the copy in the user's folder
TOOL = "/usr/local/lib/nakaniwa/start-menu.py"
HOOK = """# Nakaniwa: apps installed or updated later stay out of Windows' Start menu too (naka-start-menu)
[Trigger]
Operation = Install
Operation = Upgrade
Operation = Remove
Type = Path
Target = usr/share/applications/*.desktop

[Action]
Description = Keeping the apps out of Windows' Start menu (naka-start-menu)...
When = PostTransaction
Exec = /usr/bin/python3 {tool} sync --user {user}
Depends = python
"""


def read(path):
    try:
        return path.read_text(encoding="utf-8", errors="surrogateescape")
    except OSError:
        return None


def main_group(lines):
    """(first line after [Desktop Entry], line after the group's last one that is not blank)"""
    try:
        start = [line.strip() for line in lines].index(GROUP) + 1
    except ValueError:
        return None
    end = next((i for i in range(start, len(lines)) if lines[i].startswith("[")), len(lines))
    while end > start and not lines[end - 1].strip():
        end -= 1
    return start, end


def keys(text):
    lines = text.splitlines()
    group = main_group(lines)
    if not group:
        return None
    pairs = (line.partition("=") for line in lines[slice(*group)] if "=" in line and line[:1] != "#")
    return {k.strip(): v.strip() for k, _, v in pairs}   # the last one wins, as in GLib


def add(text, new):
    lines = text.split("\n")
    _, end = main_group(lines)
    return "\n".join(lines[:end] + new + lines[end:])


def original(text):
    """The package's file again, byte for byte: our lines are always these two, together."""
    return text.replace("\n" + "\n".join(HIDDEN), "", 1)


def in_start_menu(entry):
    """What WSLg takes (weston, rdprail-shell/app-list.c)"""
    return bool(entry) and entry.get("Type", "Application") == "Application" and "OnlyShowIn" not in entry \
        and all(entry.get(k) != "true" for k in ("Hidden", "NoDisplay", "Terminal"))


class Menu:
    def __init__(self, user):
        info = pwd.getpwnam(user)
        self.ids = info.pw_uid, info.pw_gid
        home = Path(info.pw_dir)
        self.system = Path(os.environ.get("NAKA_APPS", "/usr/share/applications"))
        self.own = Path(os.environ.get("NAKA_OWN_APPS", home / ".local/share/applications"))
        self.state = Path(os.environ.get("NAKA_START_MENU", home / ".config/nakaniwa/full/start-menu"))

    def choice(self):
        return "show" if (read(self.state) or "").strip() == "show" else "hide"

    def write(self, path, text, like=None):
        """Replace a file at once; like: keep that file's date (pacman -Qkk stays quiet after show)"""
        tmp = path.with_name(f".{path.name}.nakaniwa")
        tmp.write_text(text, encoding="utf-8", errors="surrogateescape", newline="")
        tmp.chmod(0o644)
        if like:
            os.utime(tmp, ns=(like.st_atime_ns, like.st_mtime_ns))
        elif os.geteuid() == 0:
            os.chown(tmp, *self.ids)
        tmp.replace(path)

    def folder(self, path):
        missing = [p for p in (path, *path.parents) if not p.exists()]
        path.mkdir(parents=True, exist_ok=True)
        if os.geteuid() == 0:
            for p in missing:
                os.chown(p, *self.ids)

    def choose(self, what):
        self.folder(self.state.parent)
        self.write(self.state, what + "\n")

    def is_kept(self, path):
        return KEPT in (read(path) or "").split("\n")

    def hide(self):
        self.folder(self.own)
        for path in sorted(self.system.glob("*.desktop")):
            text = read(path)
            if text is None:
                continue
            ours = original(text) != text
            if not ours and not in_start_menu(keys(text)):
                continue
            copy = self.own / path.name
            if not copy.exists() or self.is_kept(copy):
                kept = add(original(text), [KEPT])
                if read(copy) != kept:
                    self.write(copy, kept)
            if not ours:
                self.write(path, add(text, HIDDEN), like=path.stat())
        self.clean(lambda copy: HIDDEN[1] not in (read(self.system / copy.name) or ""))   # package removed

    def show(self):
        for path in sorted(self.system.glob("*.desktop")):
            text = read(path)
            if text is not None and original(text) != text:
                self.write(path, original(text), like=path.stat())
        self.clean(lambda copy: True)

    def clean(self, unwanted):
        for copy in self.own.glob("*.desktop"):
            if self.is_kept(copy) and unwanted(copy):
                copy.unlink()
        # "Open with" reads this list of each folder, and only this folder's for an app copied there
        try:
            subprocess.run(["update-desktop-database", "-q", str(self.own)], check=False,
                           stderr=subprocess.DEVNULL)
            cache = self.own / "mimeinfo.cache"
            if os.geteuid() == 0 and cache.exists():
                os.chown(cache, *self.ids)
        except OSError:
            pass

    def status(self):
        texts = [t for t in map(read, self.system.glob("*.desktop")) if t is not None]
        hidden = sum(original(t) != t for t in texts)
        shown = sum(in_start_menu(keys(t)) for t in texts)
        print(f"start menu: {self.choice()} ({hidden} apps only in Nakaniwa, {shown} in Windows' Start menu)")


def main():
    args = sys.argv[1:]
    user = ""
    if "--user" in args:
        i = args.index("--user")
        user = args[i + 1] if len(args) > i + 1 else ""
        del args[i:i + 2]
    user = user or os.environ.get("SUDO_USER") or pwd.getpwuid(os.getuid()).pw_name
    if len(args) != 1 or args[0] not in ("hide", "show", "status", "sync", "install"):
        sys.exit(__doc__)
    what, menu = args[0], Menu(user)
    if what == "status":
        return menu.status()
    if os.geteuid() != 0 and "NAKA_APPS" not in os.environ:   # /usr/share/applications is root's
        os.execvp("sudo", ["sudo", sys.executable, os.path.abspath(__file__), what, "--user", user])
    if what == "install":   # before the packages: their apps never appear in the Start menu
        Path(TOOL).parent.mkdir(parents=True, exist_ok=True)
        Path(TOOL).write_bytes(Path(__file__).read_bytes())
        hook = Path("/etc/pacman.d/hooks/zz-naka-start-menu.hook")
        hook.parent.mkdir(parents=True, exist_ok=True)
        hook.write_text(HOOK.format(tool=TOOL, user=user))
        what = "sync"
    if what in ("hide", "show"):
        menu.choose(what)
    getattr(menu, menu.choice())()
    menu.status()


if __name__ == "__main__":
    main()

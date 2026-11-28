#!/usr/bin/env python3
"""LARP Lite — the window that holds the desktop (WSLg transport).

One WSLg window, drawn by us with GTK: a slim dark title bar (icon, title, minimize,
full screen, close) above the desktop, which is a Xephyr server embedded with -parent.
Moving, resizing and full screen are asked from Linux (WSLg follows and stays in sync).

  wsld-frame.py --xephyr-display :20 --size 2400x1440 [--full]

Full screen: double-click the bar, its button, or Ctrl+Alt+F (SIGUSR1, sent by
wsld-toggle-fullscreen). In full screen, the mouse at the top shows an "Exit" pill.
The windowed size and position are remembered in ~/.config/wsl-desktop/window.geometry.
Exits when Xephyr exits; closing the window stops Xephyr (and so the session).
"""
import argparse, os, signal, subprocess, sys

# Parsed before GTK loads: GTK takes its own options (such as --display) out of the command line
ap = argparse.ArgumentParser()
ap.add_argument("--xephyr-display", required=True)
ap.add_argument("--size", default="2400x1440")
ap.add_argument("--full", action="store_true")
args = ap.parse_args()
sys.argv = sys.argv[:1]
os.environ["GDK_BACKEND"] = "x11"     # Xephyr embeds into an X11 window (WSLg also offers Wayland)
os.environ.pop("WAYLAND_DISPLAY", None)

import gi
gi.require_version("Gtk", "3.0"); gi.require_version("Gdk", "3.0"); gi.require_version("GdkX11", "3.0")
from gi.repository import Gtk, Gdk, GdkX11, GLib  # noqa: F401  (GdkX11 needed for get_xid)
from Xlib import display as xdisplay, X

TITLE = "LARP Lite"
ICON = os.path.expanduser("~/.local/share/icons/hicolor/256x256/apps/wsl-desktop.png")
BAR, EDGE = 32, 5                      # logical px
GEOFILE = os.path.expanduser("~/.config/wsl-desktop/window.geometry")
GLib.set_prgname("wsl-desktop")      # WM_CLASS: WSLg takes the taskbar icon from wsl-desktop.desktop

# Colors of the title bar: from the active rice (rice.toml [window] -> frame.conf), else the LARP night blue with gold.
# Re-read when the file changes ("rice dev" shows color edits live).
FRAMECONF = os.path.expanduser("~/.config/wsl-desktop/frame.conf")


def mix(c1, c2, t):
    a = [int(c1[i:i + 2], 16) for i in (1, 3, 5)]; b = [int(c2[i:i + 2], 16) for i in (1, 3, 5)]
    return "#%02x%02x%02x" % tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def build_css():
    col = {"bar": "#0b1230", "text": "#d9dee9", "accent": "#d7b46a"}  # Jade & Tide (docs/BRAND.md)
    try:
        for line in open(FRAMECONF):
            k, _, v = line.strip().partition("=")
            if k in col and len(v) == 7 and v.startswith("#"):
                col[k] = v
    except OSError:
        pass
    c = dict(col, hover=mix(col["bar"], col["text"], 0.12), line=mix(col["bar"], col["text"], 0.08),
             edge=mix(col["bar"], col["accent"], 0.35))
    return """
window, .wsld-frame {{ background: {bar}; }}
.wsld-bar {{ background: {bar}; border-bottom: 1px solid {line}; }}
.wsld-title {{ color: {text}; font: 10pt "Segoe UI", "Inter", "Noto Sans", sans-serif; }}
.wsld-btn {{ background: transparent; border: none; box-shadow: none; border-radius: 0;
            min-width: 42px; min-height: 30px; padding: 0; color: {text}; -gtk-icon-shadow: none; }}
.wsld-btn:hover {{ background: {hover}; }}
.wsld-close:hover {{ background: #c42b1c; color: #ffffff; }}
.wsld-pill {{ background: {bar}; color: {text}; border: 1px solid {edge};
             border-radius: 18px; padding: 6px 16px; box-shadow: none; font: 10pt sans-serif; }}
.wsld-pill:hover {{ background: {hover}; }}
""".format(**c).encode()


def frameconf_mtime():
    try:
        return os.path.getmtime(FRAMECONF)
    except OSError:
        return 0


class Frame(Gtk.Window):
    def __init__(self):
        super().__init__(title=TITLE)
        self.set_decorated(False)            # no WSLg / Windows title bar: ours instead
        # Plain (non-transparent) visual: Xephyr's window must match its parent's depth,
        # otherwise X refuses to create it (BadMatch)
        sysvis = Gdk.Screen.get_default().get_system_visual()
        if sysvis:
            self.set_visual(sysvis)
        if os.path.exists(ICON):
            self.set_icon_from_file(ICON)
        self.css = Gtk.CssProvider(); self.css.load_from_data(build_css())
        Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), self.css, 800)
        self.css_mtime = frameconf_mtime()
        GLib.timeout_add(1500, self.watch_colors)
        self.scale = self.get_scale_factor()
        w, h = (int(v) for v in args.size.split("x"))
        # Fits the screen's work area (the Windows taskbar stays visible)
        ww, wh = w // self.scale + 2 * EDGE, h // self.scale + BAR + EDGE
        try:
            mon = Gdk.Display.get_default().get_primary_monitor() or Gdk.Display.get_default().get_monitor(0)
            wa = mon.get_workarea()
            ww, wh = min(ww, int(wa.width * 0.92)), min(wh, int(wa.height * 0.92))
        except Exception:
            pass
        self.geo = None                      # last windowed geometry, saved on close
        try:
            gx, gy, gw, gh = (int(v) for v in open(GEOFILE).read().split())
            if gw >= 480 and gh >= 300:
                self.geo = (gx, gy, gw, gh)
        except Exception:
            pass
        if self.geo:
            self.set_default_size(self.geo[2], self.geo[3]); self.move(self.geo[0], self.geo[1])
        else:
            self.set_default_size(ww, wh)
            self.set_position(Gtk.WindowPosition.CENTER)

        self.xd = xdisplay.Display(os.environ.get("DISPLAY"))
        self.xephyr = None; self.child = None; self.embed = None
        self.drag = None; self.sizing = None; self.full = False

        # Outer box: the thin edges used for resizing
        self.outer = Gtk.EventBox(); self.outer.get_style_context().add_class("wsld-frame")
        self.outer.add_events(Gdk.EventMask.POINTER_MOTION_MASK | Gdk.EventMask.BUTTON_PRESS_MASK | Gdk.EventMask.BUTTON_RELEASE_MASK)
        self.outer.connect("motion-notify-event", self.on_edge_motion)
        self.outer.connect("button-press-event", self.on_edge_press)
        self.outer.connect("button-release-event", self.on_release)
        self.add(self.outer)
        self.vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.vbox.set_margin_start(EDGE); self.vbox.set_margin_end(EDGE); self.vbox.set_margin_bottom(EDGE)
        self.outer.add(self.vbox)

        # Title bar
        self.bar = Gtk.EventBox(); self.bar.get_style_context().add_class("wsld-bar")
        self.bar.set_size_request(-1, BAR)
        self.bar.add_events(Gdk.EventMask.POINTER_MOTION_MASK | Gdk.EventMask.BUTTON_PRESS_MASK | Gdk.EventMask.BUTTON_RELEASE_MASK)
        self.bar.connect("button-press-event", self.on_bar_press)
        self.bar.connect("motion-notify-event", self.on_bar_motion)
        self.bar.connect("button-release-event", self.on_release)
        hb = Gtk.Box(spacing=8); self.bar.add(hb)
        if os.path.exists(ICON):
            from gi.repository import GdkPixbuf
            pb = GdkPixbuf.Pixbuf.new_from_file_at_size(ICON, 16 * self.scale, 16 * self.scale)
            try:   # sharp at any scale (needs python3-gi-cairo)
                img = Gtk.Image.new_from_surface(Gdk.cairo_surface_create_from_pixbuf(pb, self.scale, None))
            except Exception:
                img = Gtk.Image.new_from_pixbuf(GdkPixbuf.Pixbuf.new_from_file_at_size(ICON, 16, 16))
            img.set_margin_start(10); hb.pack_start(img, False, False, 0)
        lbl = Gtk.Label(label=TITLE); lbl.get_style_context().add_class("wsld-title")
        hb.pack_start(lbl, False, False, 0)
        self.bclose = self.button("window-close-symbolic", self.on_close, "wsld-close")
        self.bfull = self.button("view-fullscreen-symbolic", lambda *_: self.toggle_full())
        self.bmin = self.button("window-minimize-symbolic", lambda *_: self.iconify())
        for b in (self.bclose, self.bfull, self.bmin):
            hb.pack_end(b, False, False, 0)
        self.vbox.pack_start(self.bar, False, False, 0)

        # The desktop: Xephyr draws into this native window
        self.area = Gtk.DrawingArea(); self.area.set_hexpand(True); self.area.set_vexpand(True)
        self.area.connect("realize", self.on_area_realize)
        self.area.connect("size-allocate", lambda *_: self.fit_child())
        self.vbox.pack_start(self.area, True, True, 0)

        self.connect("delete-event", self.on_close)
        self.connect("window-state-event", self.on_state)
        self.connect("focus-in-event", lambda *_: GLib.timeout_add(50, self.focus_child))
        self.pill = self.make_pill(); self.pill_seen = 0
        GLib.timeout_add(150, self.watch_top)
        if args.full:
            self.fullscreen()

    def watch_colors(self):
        m = frameconf_mtime()
        if m != self.css_mtime:
            self.css_mtime = m
            self.css.load_from_data(build_css())
        return True

    def button(self, icon, cb, extra=None):
        b = Gtk.Button.new_from_icon_name(icon, Gtk.IconSize.MENU)
        b.set_relief(Gtk.ReliefStyle.NONE); b.set_can_focus(False)
        b.get_style_context().add_class("wsld-btn")
        if extra:
            b.get_style_context().add_class(extra)
        b.connect("clicked", cb)
        return b

    # ---- Xephyr ---------------------------------------------------------------------------
    def on_area_realize(self, area):
        # Xephyr draws into a plain child window we create ourselves (default visual and depth),
        # so X never refuses it, whatever visual GTK picked for its own windows.
        GLib.idle_add(self.start_xephyr)

    def area_rect(self):
        a = self.area.get_allocation()
        x, y = self.area.translate_coordinates(self, 0, 0) or (0, 0)
        s = self.scale
        return x * s, y * s, max(a.width, 64) * s, max(a.height, 64) * s

    def start_xephyr(self):
        top = self.xd.create_resource_object("window", self.get_window().get_xid())
        scr = self.xd.screen()
        x, y, w, h = self.area_rect()
        self.embed = top.create_window(x, y, w, h, 0, scr.root_depth, X.InputOutput, scr.root_visual,
                                       background_pixel=scr.black_pixel, colormap=scr.default_colormap,
                                       border_pixel=0)
        self.embed.map(); self.xd.sync()
        self.xephyr = subprocess.Popen(
            ["Xephyr", args.xephyr_display, "-parent", str(self.embed.id), "-screen", "%dx%d" % (w, h),
             "-resizeable", "-no-host-grab", "-dpi", "96", "-ac", "-br", "-noreset"],
            stdout=open("/tmp/wsld-xephyr.log", "w"), stderr=subprocess.STDOUT)
        GLib.timeout_add(100, self.find_child)
        GLib.timeout_add(500, self.watch_xephyr)
        return False

    def find_child(self):
        try:
            kids = self.embed.query_tree().children
        except Exception:
            kids = []
        if not kids:
            return True
        self.child = kids[0]
        self.fit_child(); self.focus_child()
        return False

    def fit_child(self):
        if not getattr(self, "embed", None):
            return
        x, y, w, h = self.area_rect()
        try:
            self.embed.configure(x=x, y=y, width=w, height=h)
            if self.child:
                self.child.configure(x=0, y=0, width=w, height=h)
            self.xd.flush()
        except Exception:
            pass

    def focus_child(self):
        if self.child:
            try:
                self.child.set_input_focus(X.RevertToParent, X.CurrentTime); self.xd.flush()
            except Exception:
                pass
        return False

    def watch_xephyr(self):
        if self.xephyr and self.xephyr.poll() is not None:
            if self.xephyr.returncode != 0:
                sys.stderr.write("Xephyr stopped (%s):\n" % self.xephyr.returncode)
                try: sys.stderr.write(open("/tmp/wsld-xephyr.log").read()[-3000:])
                except Exception: pass
            Gtk.main_quit(); return False
        return True

    def save_geometry(self):
        if self.full:
            g = self.geo
        else:
            (x, y), (w, h) = self.get_position(), self.get_size()
            g = (x, y, w, h)
        if g:
            try:
                os.makedirs(os.path.dirname(GEOFILE), exist_ok=True)
                open(GEOFILE, "w").write("%d %d %d %d\n" % g)
            except Exception:
                pass

    def on_close(self, *_):
        if self.xephyr and self.xephyr.poll() is None:
            self.xephyr.terminate()
        Gtk.main_quit()
        return True

    # ---- full screen ----------------------------------------------------------------------
    def toggle_full(self):
        if self.full:
            self.unfullscreen()
        else:
            (x, y), (w, h) = self.get_position(), self.get_size()
            self.geo = (x, y, w, h)
            self.fullscreen()

    def on_state(self, _w, ev):
        self.full = bool(ev.new_window_state & Gdk.WindowState.FULLSCREEN)
        self.bar.set_visible(not self.full)
        m = 0 if self.full else EDGE
        self.vbox.set_margin_start(m); self.vbox.set_margin_end(m); self.vbox.set_margin_bottom(m)
        self.bfull.set_image(Gtk.Image.new_from_icon_name(
            "view-restore-symbolic" if self.full else "view-fullscreen-symbolic", Gtk.IconSize.MENU))
        if not self.full:
            self.pill.hide()
        GLib.timeout_add(150, lambda: (self.fit_child(), self.focus_child(), False)[2])

    def make_pill(self):
        p = Gtk.Window(type=Gtk.WindowType.POPUP); p.set_transient_for(self)
        b = Gtk.Button(); b.get_style_context().add_class("wsld-pill"); b.set_can_focus(False)
        hb = Gtk.Box(spacing=8)
        hb.pack_start(Gtk.Image.new_from_icon_name("view-restore-symbolic", Gtk.IconSize.MENU), False, False, 0)
        hb.pack_start(Gtk.Label(label="Exit full screen  (Ctrl+Alt+F)"), False, False, 0)
        b.add(hb); b.connect("clicked", lambda *_: (p.hide(), self.toggle_full()))
        p.add(b)
        return p

    def watch_top(self):
        # In full screen, the mouse at the very top shows the pill (like a browser)
        if not self.full:
            return True
        try:
            _s, x, y = Gdk.Display.get_default().get_default_seat().get_pointer().get_position()
        except Exception:
            return True
        mon = Gdk.Display.get_default().get_monitor_at_window(self.get_window()).get_geometry()
        if y <= mon.y + 2 and not self.pill.get_visible():
            self.pill.show_all()
            pw, ph = self.pill.get_size()
            self.pill.move(mon.x + (mon.width - pw) // 2, mon.y + 12)
            self.pill_seen = GLib.get_monotonic_time()
        elif self.pill.get_visible():
            px, py = self.pill.get_position(); pw, ph = self.pill.get_size()
            near = py - 20 <= y <= py + ph + 40 and px - 40 <= x <= px + pw + 40
            if near or y <= mon.y + 2:
                self.pill_seen = GLib.get_monotonic_time()
            elif GLib.get_monotonic_time() - self.pill_seen > 1500000:
                self.pill.hide()
        return True

    # ---- moving (title bar) ---------------------------------------------------------------
    def on_bar_press(self, _w, ev):
        if ev.button != 1:
            return False
        if ev.type == Gdk.EventType._2BUTTON_PRESS:
            self.drag = None; self.toggle_full(); return True
        if not self.full:
            x, y = self.get_position()
            self.drag = (ev.x_root, ev.y_root, x, y)
        return True

    def on_bar_motion(self, _w, ev):
        if self.drag:
            x0, y0, wx, wy = self.drag
            self.move(int(wx + ev.x_root - x0), int(wy + ev.y_root - y0))
        return True

    def on_release(self, *_):
        self.drag = None; self.sizing = None
        GLib.timeout_add(50, self.focus_child)
        return False

    # ---- resizing (edges) -----------------------------------------------------------------
    def zone(self, ev):
        a = self.outer.get_allocation(); g = EDGE + 2
        l, r, b = ev.x < g, ev.x > a.width - g, ev.y > a.height - g
        return ("l" if l else "") + ("r" if r else "") + ("b" if b else "")

    CURSORS = {"l": "w-resize", "r": "e-resize", "b": "s-resize", "lb": "sw-resize", "rb": "se-resize"}

    def on_edge_motion(self, _w, ev):
        if self.sizing:
            z, x0, y0, wx, wy, ww, wh = self.sizing
            dx, dy = ev.x_root - x0, ev.y_root - y0
            nw, nh, nx = ww, wh, wx
            if "r" in z: nw = max(480, ww + dx)
            if "l" in z: nw = max(480, ww - dx); nx = wx + (ww - nw)
            if "b" in z: nh = max(300, wh + dy)
            if nx != wx: self.move(int(nx), int(wy))
            self.resize(int(nw), int(nh))
            return True
        z = "" if self.full else self.zone(ev)
        cur = Gdk.Cursor.new_from_name(self.get_display(), self.CURSORS[z]) if z in self.CURSORS else None
        self.outer.get_window().set_cursor(cur)
        return False

    def on_edge_press(self, _w, ev):
        z = "" if self.full else self.zone(ev)
        if ev.button == 1 and z in self.CURSORS:
            x, y = self.get_position(); w, h = self.get_size()
            self.sizing = (z, ev.x_root, ev.y_root, x, y, w, h)
            return True
        return False


signal.signal(signal.SIGTERM, lambda *_: Gtk.main_quit())
win = Frame()
# Ctrl+Alt+F (inside the desktop) sends SIGUSR1: switch window <-> full screen
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGUSR1, lambda *_: (win.toggle_full(), True)[1])
win.show_all()
Gtk.main()
win.save_geometry()
if win.xephyr and win.xephyr.poll() is None:
    win.xephyr.terminate()

// Vesper: the desktop shell of the rice (Quickshell), made from Nakaniwa's default look:
//   the rail on the left, the only bar (Rail.qml), and the time in the sky (SkyClock.qml);
//   the desktop: its right-click menu (terminal, files, background, displays, Settings);
//   Activities (Super, or the Nakaniwa button): the desktops, the windows, a search for apps;
//   the apps grid (Super+A, a button of the rail);
//   the control center / quick settings (Super+S, its button);
//   the date menu: the notifications and a calendar (a click on the clock, Super+M);
//   where a window dragged to a screen edge will go (naka-edges: qs ipc call snap place left NAKA-1);
//   the window switcher (Alt+Tab: Hyprland's global shortcuts quickshell:switcher-next / -prev).
// Only the rail and the desktop surface are always loaded; they follow Wayland's events and run no
// timer. The other views exist only while open.
//   qs ipc call overview toggle | apps toggle | control toggle     (naka-run overview | apps | settings)
//   qs ipc call datemenu toggle                                     (naka-run calendar)
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

ShellRoot {
    id: root
    property bool open: false          // control center
    property string view: ""           // "", "windows" (Activities) or "apps" (grid)
    property string snapSide: ""       // "", "left", "right" or "maxon": the edge preview
    property string snapScreen: ""
    property bool switching: false     // the window switcher (Alt+Tab)
    property bool dateMenu: false      // the notifications and the calendar (the clock, Super+M)

    IpcHandler {
        target: "control"
        function toggle(): void { root.open = !root.open }
        function open(): void { root.open = true }
        function dismiss(): void { root.open = false }
    }
    IpcHandler {
        target: "overview"
        function toggle(): void { root.view = root.view === "windows" ? "" : "windows" }
        function open(): void { root.view = "windows" }
        function dismiss(): void { root.view = "" }
    }
    IpcHandler {
        target: "apps"
        function toggle(): void { root.view = root.view === "apps" ? "" : "apps" }
        function open(): void { root.view = "apps" }
        function dismiss(): void { root.view = "" }
    }

    IpcHandler {
        target: "datemenu"
        function toggle(): void { root.dateMenu = !root.dateMenu }
        function open(): void { root.dateMenu = true }
        function dismiss(): void { root.dateMenu = false }
    }

    IpcHandler {
        target: "snap"
        function place(side: string, screen: string): void { root.snapScreen = screen; root.snapSide = side }
        function hide(): void { root.snapSide = "" }
    }

    // Alt+Tab / Alt+Shift+Tab: open the switcher on the window used before, then step through;
    // Hyprland sends switcher-commit when Alt is let go (hyprland.lua), also when that comes
    // before the switcher has the keyboard (a quick Alt+Tab)
    GlobalShortcut {
        name: "switcher-next"
        description: "Switch windows (Alt+Tab)"
        onPressed: { if (switcher.item) switcher.item.step(1); else root.startSwitch(false) }
    }
    GlobalShortcut {
        name: "switcher-prev"
        description: "Switch windows backward (Alt+Shift+Tab)"
        onPressed: { if (switcher.item) switcher.item.step(-1); else root.startSwitch(true) }
    }
    GlobalShortcut {
        name: "switcher-commit"
        description: "Go to the window chosen in the switcher (Alt let go)"
        onPressed: if (switcher.item) switcher.item.commit()
    }
    // the windows, last used first: the switcher's order (follows Hyprland's events, no timer)
    property var recent: []
    Connections {
        target: Hyprland
        function onActiveToplevelChanged() {
            const t = Hyprland.activeToplevel
            if (!t) return
            root.recent = [t.address].concat(root.recent.filter(a => a !== t.address)).slice(0, 64)
        }
    }
    // go to the chosen window once the switcher has let go of the keyboard (Hyprland keeps the
    // focus on a layer that holds it); a hidden window comes back the way the dock brings it back
    property var picked: null
    function pick(t) { root.picked = t; root.switching = false; goLater.restart() }
    Timer { id: goLater; interval: 30; onTriggered: { root.goTo(root.picked); root.picked = null } }
    function goTo(t) {
        if (!t || !t.wayland) return
        if (t.workspace && t.workspace.name === "special:hidden") { t.wayland.activate(); return }
        Hyprland.dispatch("hl.dsp.focus({ window = \"address:0x" + String(t.address).replace(/^0x/, "") + "\" })")
        Hyprland.dispatch("hl.dsp.window.bring_to_top()")
    }
    function startSwitch(back) { root.view = ""; root.open = false; switcher.back = back; root.switching = true }

    // the desktop's right-click menu (under the windows)
    Variants {
        model: Quickshell.screens
        Desktop {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens
        Rail {
            required property var modelData
            screen: modelData
            appsOpen: root.view === "apps"
            onShowApps: root.view = root.view === "apps" ? "" : "apps"
            onShowOverview: root.view = root.view === "windows" ? "" : "windows"
            onShowControl: root.open = !root.open
            onShowDates: root.dateMenu = !root.dateMenu
        }
    }

    Variants {
        model: Quickshell.screens
        SkyClock {
            required property var modelData
            screen: modelData
        }
    }

    LazyLoader {
        active: root.view !== ""
        Overview {
            mode: root.view || "windows"
            onCloseRequested: root.view = ""
            onModeRequested: (m) => root.view = m
        }
    }

    LazyLoader {
        active: root.snapSide !== ""
        SnapPreview {
            side: root.snapSide || "left"
            screen: Quickshell.screens.find(s => s.name === root.snapScreen) ?? Quickshell.screens[0]
        }
    }

    LazyLoader {
        id: switcher
        property bool back: false
        active: root.switching
        Switcher {
            index: switcher.back ? -1 : 1
            recent: root.recent
            onCloseRequested: root.switching = false
            onPicked: (t) => root.pick(t)
        }
    }

    LazyLoader {
        active: root.dateMenu
        DateMenu { onCloseRequested: root.dateMenu = false }
    }

    LazyLoader {
        active: root.open
        ControlCenter { onCloseRequested: root.open = false }
    }
}

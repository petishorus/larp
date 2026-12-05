// Jade & Tide — the desktop shell of the base rice (Quickshell), with Ubuntu's ergonomics:
//   the dock on the left (pinned apps and open windows: the taskbar), always there;
//   the desktop: its right-click menu (terminal, files, background, displays, Settings);
//   Activities (Super, or the logo of the bar): the desktops, the windows, a search for apps;
//   the apps grid (Super+A, the button at the bottom of the dock);
//   the control center / quick settings (Super+S, the right of the bar);
//   where a window dragged to a screen edge will go (larp-edges: qs ipc call snap place left LARP-1).
// Only the dock and the desktop surface are always loaded; they follow Wayland's events and run no
// timer. The other views exist only while open.
//   qs ipc call overview toggle | apps toggle | control toggle     (larp-run overview | apps | settings)
import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    id: root
    property bool open: false          // control center
    property string view: ""           // "", "windows" (Activities) or "apps" (grid)
    property string snapSide: ""       // "", "left", "right" or "maxon": the edge preview
    property string snapScreen: ""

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
        target: "snap"
        function place(side: string, screen: string): void { root.snapScreen = screen; root.snapSide = side }
        function hide(): void { root.snapSide = "" }
    }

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
        Dock {
            required property var modelData
            screen: modelData
            appsOpen: root.view === "apps"
            onShowApps: root.view = root.view === "apps" ? "" : "apps"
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
        active: root.open
        ControlCenter { onCloseRequested: root.open = false }
    }
}

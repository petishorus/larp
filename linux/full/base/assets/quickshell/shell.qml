// Jade & Tide — the widgets of the base rice (Quickshell): the control center that drops from the
// bar (button at the right of the bar, or larp-control). It costs nothing while closed: no timer
// runs, the system figures are read only while it is open.
//   larp-control            open / close it   (qs ipc call control toggle)
import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    id: root
    property bool open: false

    IpcHandler {
        target: "control"
        function toggle(): void { root.open = !root.open }
        function show(): void { root.open = true }
        function hide(): void { root.open = false }
    }

    LazyLoader {
        active: root.open
        ControlCenter { onCloseRequested: root.open = false }
    }
}

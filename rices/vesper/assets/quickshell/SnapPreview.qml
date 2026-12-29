// Where a dragged window will go when the button is released on a screen edge (like GNOME and
// Windows): a soft second frame over half of the screen (left / right) or all of it (maxon: the top).
// naka-edges says it: qs ipc call snap place left|right|maxon SCREEN, qs ipc call snap hide.
// The surface exists only while shown; it takes no click (an empty input mask).
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: win
    property string side: "left"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Normal          // inside the room the bar and the dock leave
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "naka-snap"
    mask: Region {}

    readonly property int gap: 6
    Rectangle {
        id: frame
        y: win.gap
        height: win.height - 2 * win.gap
        x: win.side === "right" ? win.width / 2 + win.gap / 2 : win.gap
        width: win.side === "maxon" ? win.width - 2 * win.gap : win.width / 2 - win.gap * 1.5
        radius: 16
        color: Qt.rgba(0.94, 0.54, 0.63, 0.16)
        border.color: Qt.rgba(0.94, 0.54, 0.63, 0.65)
        border.width: 2
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: 110 } }
        Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }
}

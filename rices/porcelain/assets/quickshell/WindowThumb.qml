// A window in the overview: its picture (taken once), its icon and title. Click: go to it;
// middle click or the cross: close it; drag it onto a desktop at the top: move it there.
import Quickshell
import Quickshell.Wayland
import QtQuick

Item {
    id: thumb
    property var toplevel                       // a HyprlandToplevel
    property real homeX: 0
    property real homeY: 0
    signal chosen()
    signal closeAsked()

    x: homeX; y: homeY
    z: ma.drag.active ? 10 : 0
    Drag.active: ma.drag.active
    Drag.keys: ["larp-window"]
    Drag.hotSpot.x: width / 2; Drag.hotSpot.y: height / 2

    readonly property var entry: toplevel && toplevel.wayland ? DesktopEntries.heuristicLookup(toplevel.wayland.appId) : null

    Rectangle {
        id: frame
        anchors.fill: parent
        radius: 12
        color: Theme.surface
        border.width: ma.containsMouse ? 2 : 1
        border.color: ma.containsMouse ? Theme.accent : Theme.line
        clip: true
        ScreencopyView {
            id: pic
            anchors { fill: parent; margins: 1 }
            captureSource: thumb.toplevel ? thumb.toplevel.wayland : null
            live: false
            opacity: hasContent ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }
        Image {      // until (or if) the picture comes
            visible: !pic.hasContent
            anchors.centerIn: parent
            width: 64; height: 64; sourceSize.width: 128; sourceSize.height: 128
            source: Quickshell.iconPath(thumb.entry ? thumb.entry.icon : "", "application-x-executable")
        }
    }
    scale: ma.drag.active ? 0.6 : (ma.containsMouse ? 1.02 : 1)
    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

    // icon and title under the window
    Row {
        anchors { top: frame.bottom; topMargin: 8; horizontalCenter: parent.horizontalCenter }
        spacing: 7
        visible: !ma.drag.active
        Image {
            width: 18; height: 18; sourceSize.width: 36; sourceSize.height: 36
            source: Quickshell.iconPath(thumb.entry ? thumb.entry.icon : "", "application-x-executable")
        }
        Text {
            text: thumb.toplevel ? thumb.toplevel.title : ""
            width: Math.min(implicitWidth, thumb.width - 30); elide: Text.ElideRight
            font.family: Theme.font; font.pixelSize: 12; color: ma.containsMouse ? Theme.bright : Theme.text
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        drag.target: thumb
        drag.threshold: 12
        onReleased: {
            if (drag.active) { thumb.Drag.drop(); thumb.x = Qt.binding(() => thumb.homeX); thumb.y = Qt.binding(() => thumb.homeY) }
        }
        onClicked: (e) => e.button === Qt.MiddleButton ? thumb.closeAsked() : thumb.chosen()
    }

    // close button, top right, under the mouse
    Rectangle {
        visible: ma.containsMouse || closeArea.containsMouse
        anchors { top: parent.top; right: parent.right; margins: -10 }
        width: 26; height: 26; radius: 16
        color: closeArea.containsMouse ? Theme.red : Theme.surface2
        border.width: 1; border.color: Theme.line
        Text { anchors.centerIn: parent; text: Theme.ic(0xf00d); font.family: Theme.icons; font.pixelSize: 12
               color: closeArea.containsMouse ? Theme.textOnAccent : Theme.text }
        MouseArea { id: closeArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: thumb.closeAsked() }
    }
}

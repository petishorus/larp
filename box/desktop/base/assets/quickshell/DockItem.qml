// One app of the dock: its icon, a dot per open window on the left edge (gold: the active one,
// dim: hidden), a soft highlight under the mouse and for the active app.
import Quickshell
import QtQuick

Item {
    id: item
    property var app
    property var hidden: []
    property int size: 50
    signal activated()
    signal launchRequested()
    signal menuRequested(Item at)
    signal hovered(Item at, bool on)

    readonly property var windows: app ? app.windows : []
    readonly property bool active: windows.some(t => t.activated)
    readonly property string iconName: app && app.entry && app.entry.icon ? app.entry.icon : (app ? app.id : "")

    width: size; height: size

    Rectangle {
        anchors.fill: parent; radius: 14
        color: item.active ? Qt.rgba(0.84, 0.71, 0.42, 0.18) : (area.containsMouse ? Theme.surface2 : "transparent")
        border.width: item.active ? 1 : 0
        border.color: Qt.rgba(0.84, 0.71, 0.42, 0.5)
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    Image {
        id: icon
        anchors.centerIn: parent
        width: 36; height: 36
        sourceSize.width: 72; sourceSize.height: 72     // sharp at scale 2
        source: Quickshell.iconPath(item.iconName, "application-x-executable")
        asynchronous: true
        smooth: true
        scale: area.pressed ? 0.9 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
    }

    // one dot per window (at most 3), on the left edge
    Column {
        anchors { left: parent.left; leftMargin: -5; verticalCenter: parent.verticalCenter }
        spacing: 3
        Repeater {
            model: Math.min(3, item.windows.length)
            delegate: Rectangle {
                required property int index
                width: 4; height: item.active && index === 0 ? 10 : 4; radius: 2
                color: item.active ? Theme.gold : (item.hidden.indexOf(item.windows[index]) >= 0 ? Theme.mute : Theme.jade)
                Behavior on height { NumberAnimation { duration: 120 } }
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onEntered: item.hovered(item, true)
        onExited: item.hovered(item, false)
        onClicked: (e) => {
            item.hovered(item, false)
            if (e.button === Qt.MiddleButton) item.launchRequested()
            else if (e.button === Qt.RightButton) item.menuRequested(item)
            else item.activated()
        }
    }
}

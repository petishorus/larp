// One app of the rail: its icon on a soft disc when it is the active one, and a dot of light on its
// left per open window (dim: hidden).
import QtQuick

Item {
    id: item
    property var app
    signal activated()
    signal launchRequested()
    signal menuRequested(Item at)
    signal hovered(Item at, bool on)

    readonly property var windows: app ? app.windows : []
    readonly property bool active: windows.some(t => t.activated)

    width: 46; height: 46

    Rectangle {
        anchors.fill: parent; radius: 23
        color: item.active ? Qt.rgba(1, 0.80, 0.68, 0.20) : (area.containsMouse ? Qt.rgba(1, 0.85, 0.75, 0.10) : "transparent")
        Behavior on color { ColorAnimation { duration: 140 } }
    }
    Image {
        anchors.centerIn: parent
        width: 32; height: 32
        sourceSize.width: 64; sourceSize.height: 64     // sharp at scale 2
        source: Apps.icon(item.app)
        asynchronous: true
        smooth: true
        scale: area.pressed ? 0.9 : (area.containsMouse ? 1.08 : 1)
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    }
    Column {
        anchors { left: parent.left; leftMargin: -5; verticalCenter: parent.verticalCenter }
        spacing: 3
        Repeater {
            model: Math.min(3, item.windows.length)
            delegate: Rectangle {
                required property int index
                width: 4; height: 4; radius: 2
                color: item.active ? Theme.accent : (Apps.hidden.indexOf(item.windows[index]) >= 0 ? Theme.mute : Theme.second)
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

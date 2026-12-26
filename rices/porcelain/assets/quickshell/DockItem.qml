// One app of the dock: its icon rises a little under the mouse; under it a cobalt line for the
// active app, a dot per open window otherwise (pale: hidden).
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

    width: 50; height: 50

    Image {
        anchors.horizontalCenter: parent.horizontalCenter
        y: area.containsMouse ? 0 : 3
        width: 40; height: 40
        sourceSize.width: 80; sourceSize.height: 80     // sharp at scale 2
        source: Apps.icon(item.app)
        asynchronous: true
        smooth: true
        scale: area.pressed ? 0.92 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
        Behavior on y { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }

    Row {
        anchors { bottom: parent.bottom; bottomMargin: -2; horizontalCenter: parent.horizontalCenter }
        spacing: 3
        Repeater {
            model: item.active ? 1 : Math.min(3, item.windows.length)
            delegate: Rectangle {
                required property int index
                width: item.active ? 16 : 4; height: 4; radius: 2
                color: item.active ? Theme.accent : (Apps.hidden.indexOf(item.windows[index]) >= 0 ? Theme.line : Theme.dim)
                Behavior on width { NumberAnimation { duration: 140 } }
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

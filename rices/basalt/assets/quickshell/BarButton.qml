// A flat, square button of the taskbar: an icon (Nerd Font) or a text, ember under the mouse.
import QtQuick

Rectangle {
    id: b
    property int icon: 0
    property string label: ""
    property color tint: Theme.text
    signal clicked()
    signal rightClicked()
    signal middleClicked()
    signal wheeled(bool up)
    implicitWidth: Math.max(36, t.implicitWidth + 20)
    height: parent ? parent.height : 40
    color: area.containsMouse ? Theme.surface2 : "transparent"
    Text {
        id: t
        anchors.centerIn: parent
        text: b.icon ? Theme.ic(b.icon) : b.label
        font.family: b.icon ? Theme.icons : Theme.font
        font.pixelSize: b.icon ? 15 : 12
        color: area.containsMouse ? Theme.accent : b.tint
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: (e) => e.button === Qt.RightButton ? b.rightClicked() : (e.button === Qt.MiddleButton ? b.middleClicked() : b.clicked())
        onWheel: (w) => b.wheeled(w.angleDelta.y > 0)
    }
}

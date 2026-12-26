// A round button of the rail: an icon (Nerd Font), lit while its view is open.
import QtQuick

Rectangle {
    id: b
    property int icon: 0
    property bool on: false
    signal clicked()
    signal rightClicked()
    signal middleClicked()
    signal wheeled(bool up)
    width: 46; height: 46; radius: 23
    color: on ? Theme.accent : (area.containsMouse ? Qt.rgba(1, 0.85, 0.75, 0.12) : "transparent")
    Text { anchors.centerIn: parent; text: Theme.ic(b.icon); font.family: Theme.icons; font.pixelSize: 18; color: b.on ? Theme.textOnAccent : Theme.text }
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

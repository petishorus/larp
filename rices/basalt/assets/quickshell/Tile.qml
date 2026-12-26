// A square button of the control center: an icon, a label, lit (accent) when its feature is on
import QtQuick

Rectangle {
    id: tile
    property int icon: 0
    property string label: ""
    property bool on: false
    signal clicked()

    implicitWidth: 104; implicitHeight: 70
    radius: 0
    color: on ? Qt.rgba(1.00, 0.42, 0.24, 0.22) : (area.containsMouse ? Theme.surface2 : Theme.surface)
    border.width: 1
    border.color: on ? Qt.rgba(1.00, 0.42, 0.24, 0.7) : Qt.rgba(0.22, 0.23, 0.25, 0.6)
    Behavior on color { ColorAnimation { duration: 120 } }

    Column {
        anchors.centerIn: parent
        spacing: 6
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Theme.ic(tile.icon); font.family: Theme.icons; font.pixelSize: 19
            color: tile.on ? Theme.accent : Theme.text
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(implicitWidth, tile.width - 10); elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
            text: tile.label; font.family: Theme.narrow; font.pixelSize: 11
            color: tile.on ? Theme.bright : Theme.dim
        }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tile.clicked() }
}

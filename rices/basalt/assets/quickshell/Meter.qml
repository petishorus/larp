// A thin labelled bar (cpu, memory, disk) of the control center
import QtQuick

Column {
    id: m
    property string label: ""
    property real value: 0          // 0..1
    property string detail: ""
    property color tint: Theme.second
    spacing: 5
    width: 100

    Row {
        width: parent.width
        Text { text: m.label; font.family: Theme.narrow; font.pixelSize: 10; color: Theme.dim; width: parent.width / 2 }
        Text {
            text: m.detail; font.family: Theme.narrow; font.pixelSize: 10; color: Theme.text
            width: parent.width / 2; horizontalAlignment: Text.AlignRight
        }
    }
    Rectangle {
        width: parent.width; height: 5; radius: 0; color: Theme.surface2
        Rectangle {
            width: Math.max(5, parent.width * Math.min(1, m.value)); height: parent.height; radius: 0
            color: m.value > 0.85 ? Theme.red : m.tint
            Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
        }
    }
}

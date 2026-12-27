// The icons of the programs that run in the background (StatusNotifier): click, or right click: menu
import Quickshell
import Quickshell.Services.SystemTray
import QtQuick

Column {
    id: tray
    spacing: 10
    visible: SystemTray.items.values.length > 0
    Repeater {
        model: SystemTray.items
        delegate: Image {
            id: icon
            required property var modelData
            width: 16; height: 16
            sourceSize.width: 32; sourceSize.height: 32
            source: modelData.icon
            QsMenuAnchor { id: menu; menu: icon.modelData.menu; anchor.item: icon; anchor.edges: Edges.Right; anchor.gravity: Edges.Right }
            MouseArea {
                anchors.fill: parent; anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                onClicked: (e) => {
                    if (e.button === Qt.RightButton || icon.modelData.onlyMenu) { if (icon.modelData.hasMenu) menu.open() }
                    else if (e.button === Qt.MiddleButton) icon.modelData.secondaryActivate()
                    else icon.modelData.activate()
                }
            }
        }
    }
}

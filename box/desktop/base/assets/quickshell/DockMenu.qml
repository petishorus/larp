// The right-click menu of a dock app: its open windows, a new window, pin / unpin, close.
// A click elsewhere or Escape closes it.
import Quickshell
import Quickshell.Hyprland
import QtQuick

PopupWindow {
    id: menu
    property var dock
    property var app: null
    property Item at: null
    signal runRequested(var app)

    function openFor(a, item) { app = a; at = item; visible = true }
    function close() { visible = false }

    anchor.item: at ?? dock.contentItem
    anchor.edges: Edges.Right
    anchor.gravity: Edges.Right
    anchor.margins.left: 10
    implicitWidth: 250
    implicitHeight: body.implicitHeight + 12
    color: "transparent"

    HyprlandFocusGrab { windows: [menu]; active: menu.visible; onCleared: menu.close() }

    readonly property var windows: app ? app.windows : []
    readonly property var entries: {
        const list = []
        for (const t of windows) list.push({ label: t.title || (app.entry ? app.entry.name : app.id), icon: 0xf2d0, act: () => t.activate(), bold: t.activated })
        if (windows.length) list.push({ sep: true })
        list.push({ label: "New window", icon: 0xf067, act: () => menu.runRequested(app) })
        if (app) list.push({ label: app.pinned ? "Unpin from the dock" : "Pin to the dock", icon: 0xf08d, act: () => Pins.toggle(app.id) })
        if (windows.length) list.push({ label: windows.length > 1 ? "Close " + windows.length + " windows" : "Close", icon: 0xf00d, act: () => windows.slice().forEach(t => t.close()), red: true })
        return list
    }

    Rectangle {
        anchors.fill: parent; radius: 14; color: Theme.bg
        border.width: 1; border.color: Qt.rgba(0.84, 0.71, 0.42, 0.45)
        focus: true
        Keys.onEscapePressed: menu.close()
        Column {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
            Text {
                width: parent.width; leftPadding: 10; topPadding: 4; bottomPadding: 6
                text: menu.app ? (menu.app.entry ? menu.app.entry.name : menu.app.id) : ""
                font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.gold
            }
            Repeater {
                model: menu.entries
                delegate: Item {
                    required property var modelData
                    width: body.width; height: modelData.sep ? 9 : 32
                    Rectangle { visible: !!modelData.sep; anchors.centerIn: parent; width: parent.width - 16; height: 1; color: Theme.line }
                    Rectangle {
                        visible: !modelData.sep; anchors.fill: parent; radius: 9
                        color: ma.containsMouse ? Theme.surface2 : "transparent"
                        Row {
                            anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            spacing: 10
                            Text { text: Theme.ic(modelData.icon || 0x20); font.family: Theme.icons; font.pixelSize: 13; width: 16
                                   color: modelData.red ? Theme.red : Theme.jade; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: modelData.label || ""; width: parent.width - 26; elide: Text.ElideRight
                                   font.family: Theme.font; font.pixelSize: 12; font.weight: modelData.bold ? Font.DemiBold : Font.Normal
                                   color: modelData.red ? Theme.red : Theme.text; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    enabled: !modelData.sep; onClicked: { menu.close(); modelData.act() } }
                    }
                }
            }
        }
    }
}

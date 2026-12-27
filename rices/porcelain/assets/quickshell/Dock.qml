// The dock: a floating tray of white glaze at the bottom of the screen, and the taskbar at the same
// time: the pinned apps, the other open apps, then the apps grid.
//   click         start the app, bring its window to the front, or hide the active one
//   middle click  a new window of the app
//   right click   its windows, new window, pin / unpin, close
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: dock
    signal showApps()
    property bool appsOpen: false

    anchors.bottom: true                       // one edge only: centered on it
    margins.bottom: 10
    implicitWidth: row.implicitWidth + 24
    implicitHeight: 64
    exclusiveZone: 64
    color: "transparent"
    WlrLayershell.namespace: "larp-dock"
    WlrLayershell.layer: WlrLayer.Top

    Rectangle {
        id: card
        anchors.fill: parent
        radius: 22
        color: Theme.bg
        border.width: 1; border.color: Theme.line

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 6
            Repeater {
                model: Apps.list
                delegate: DockItem {
                    required property var modelData
                    app: modelData
                    onActivated: { menu.close(); Apps.click(modelData) }
                    onLaunchRequested: Apps.launch(modelData)
                    onMenuRequested: (item) => menu.openFor(modelData, item)
                    onHovered: (item, on) => on ? tip.show(modelData, item) : tip.hide()
                }
            }
            // a hairline, then the apps grid (Super+A)
            Item {
                width: 9; height: 50
                Rectangle { anchors.centerIn: parent; width: 1; height: 30; color: Theme.line }
            }
            Rectangle {
                width: 50; height: 50; radius: 15
                color: dock.appsOpen ? Theme.accent : (ga.containsMouse ? Theme.surface2 : "transparent")
                Text {
                    anchors.centerIn: parent
                    text: Theme.ic(0xf003b); font.family: Theme.icons; font.pixelSize: 21
                    color: dock.appsOpen ? Theme.textOnAccent : Theme.accent
                }
                MouseArea { id: ga; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: dock.showApps() }
            }
        }
    }

    // the name of the app under the mouse
    PopupWindow {
        id: tip
        property string label: ""
        property Item at: null
        function show(a, item) { label = Apps.name(a); at = item; visible = true }
        function hide() { visible = false }
        anchor.item: at ?? card
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Top
        anchor.margins.top: -14
        implicitWidth: tipText.implicitWidth + 24
        implicitHeight: 30
        color: "transparent"
        Rectangle {
            anchors.fill: parent; radius: 10; color: Theme.text
            Text { id: tipText; anchors.centerIn: parent; text: tip.label; font.family: Theme.font; font.pixelSize: 12; color: Theme.textOnAccent }
        }
    }

    DockMenu { id: menu; dock: dock; onRunRequested: (a) => Apps.launch(a) }
}

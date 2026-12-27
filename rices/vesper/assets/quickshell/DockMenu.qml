// The right-click menu of a dock app: its open windows, a new window, pin / unpin, close.
// A click elsewhere closes it.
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
    anchor.margins.left: 14
    implicitWidth: 300
    implicitHeight: body.implicitHeight + 12
    color: "transparent"

    // Hyprland's grab: a click elsewhere closes the menu, and the keyboard comes to it (Escape closes
    // it over any window; Quickshell's grabFocus leaves the keys to that window). Only once the popup
    // is on screen: active before, the grab never sees the click elsewhere.
    HyprlandFocusGrab { windows: [menu]; active: menu.backingWindowVisible; onCleared: menu.close() }

    readonly property var windows: app ? app.windows : []
    readonly property var entries: {
        const list = []
        for (const t of windows) list.push({ label: t.title || (app.entry ? app.entry.name : app.id), icon: 0xf2d0, act: () => t.activate(), bold: t.activated })
        if (windows.length) list.push({ sep: true })
        list.push({ label: Theme.t("New window", "Nouvelle fenêtre"), icon: 0xf067, act: () => menu.runRequested(app) })
        // the other GPU, as GNOME offers when the PC has two (3D programs and games: prime-run)
        if (app && app.entry && Pins.dgpu) {
            const on = Pins.prefersDgpu(app.entry)
            list.push({ label: on ? Theme.t("Launch using Integrated Graphics Card", "Lancer avec la carte graphique intégrée") : Theme.t("Launch using Discrete Graphics Card", "Lancer avec la carte graphique dédiée"),
                        icon: 0xf2db, act: () => Pins.run(app.entry, !on) })
        }
        // a terminal with tabs: a new tab in its window (Ctrl+Shift+T, like Ghostty's own right click › Tab)
        if (app && app.id.indexOf("ghostty") >= 0 && windows.length)
            list.push({ label: Theme.t("New tab", "Nouvel onglet"), icon: 0xf0415, act: () => {
                const t = windows.find(w => w.activated) || windows[0]
                t.activate()
                Quickshell.execDetached(["sh", "-c", "sleep 0.25; wtype -M ctrl -M shift t -m shift -m ctrl"])
            } })
        if (app) list.push({ label: app.pinned ? Theme.t("Unpin from the dock", "Détacher du dock") : Theme.t("Pin to the dock", "Épingler au dock"), icon: 0xf08d, act: () => Pins.toggle(app.id) })
        if (windows.length) list.push({ label: windows.length > 1 ? Theme.t("Close " + windows.length + " windows", "Fermer " + windows.length + " fenêtres") : Theme.t("Close", "Fermer"), icon: 0xf00d, act: () => windows.slice().forEach(t => t.close()), red: true })
        return list
    }

    Rectangle {
        anchors.fill: parent; radius: 19; color: Theme.bg
        border.width: 1; border.color: Qt.rgba(1.00, 0.70, 0.42, 0.45)
        focus: true
        Keys.onEscapePressed: menu.close()
        Column {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
            Text {
                width: parent.width; leftPadding: 10; topPadding: 4; bottomPadding: 6
                text: menu.app ? (menu.app.entry ? menu.app.entry.name : menu.app.id) : ""
                font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.accent
            }
            Repeater {
                model: menu.entries
                delegate: Item {
                    required property var modelData
                    width: body.width; height: modelData.sep ? 9 : 32
                    Rectangle { visible: !!modelData.sep; anchors.centerIn: parent; width: parent.width - 16; height: 1; color: Theme.line }
                    Rectangle {
                        visible: !modelData.sep; anchors.fill: parent; radius: 12
                        color: ma.containsMouse ? Theme.surface2 : "transparent"
                        Row {
                            anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            spacing: 10
                            Text { text: Theme.ic(modelData.icon || 0x20); font.family: Theme.icons; font.pixelSize: 13; width: 16
                                   color: modelData.red ? Theme.red : Theme.second; anchors.verticalCenter: parent.verticalCenter }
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

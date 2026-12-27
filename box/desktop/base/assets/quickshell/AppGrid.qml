// The grid of apps (Super+A, the button at the bottom of the dock), filtered by the search of the
// overview. Click or Return: start the app; right click: a menu (pin to / unpin from the dock,
// and the other GPU when the PC has two, as on GNOME).
import Quickshell
import QtQuick

Item {
    id: grid
    property string query: ""
    signal launched()

    readonly property var all: DesktopEntries.applications.values
        .filter(e => !e.noDisplay)
        .sort((a, b) => a.name.localeCompare(b.name))
    readonly property var shown: {
        const q = query.trim().toLowerCase()
        if (!q) return all
        const hit = (e) => [e.name, e.genericName, e.comment, (e.keywords || []).join(" "), e.id]
                            .some(s => (s || "").toLowerCase().includes(q))
        const starts = all.filter(e => e.name.toLowerCase().startsWith(q))
        return starts.concat(all.filter(e => !e.name.toLowerCase().startsWith(q) && hit(e)))
    }
    function launch(e) { if (!e) return; Pins.run(e); grid.launched() }
    function launchCurrent() { launch(shown[Math.max(0, view.currentIndex)]) }
    function move(dx, dy) {
        const cols = Math.max(1, Math.floor(view.width / view.cellWidth))
        view.currentIndex = Math.max(0, Math.min(shown.length - 1, view.currentIndex + dx + dy * cols))
    }
    onQueryChanged: view.currentIndex = 0

    GridView {
        id: view
        readonly property int cols: Math.max(1, Math.min(7, Math.floor(grid.width / 156)))
        width: cols * 156
        anchors { top: parent.top; bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        cellWidth: 156; cellHeight: 144
        clip: true
        model: grid.shown
        currentIndex: 0
        boundsBehavior: Flickable.StopAtBounds
        delegate: Item {
            id: cellItem
            required property var modelData
            required property int index
            width: view.cellWidth; height: view.cellHeight
            readonly property bool current: GridView.isCurrentItem && grid.query.length > 0
            Rectangle {
                anchors { fill: parent; margins: 6 }
                radius: 16
                color: ma.containsMouse || cellItem.current ? Theme.surface2 : "transparent"
                border.width: cellItem.current ? 1 : 0
                border.color: Qt.rgba(0.84, 0.71, 0.42, 0.6)
            }
            Image {
                id: ic
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 18 }
                width: 64; height: 64
                sourceSize.width: 128; sourceSize.height: 128
                source: Quickshell.iconPath(cellItem.modelData.icon, "application-x-executable")
                asynchronous: true
            }
            Text {
                anchors { top: ic.bottom; topMargin: 10; left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10 }
                horizontalAlignment: Text.AlignHCenter
                text: cellItem.modelData.name
                elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.Wrap
                font.family: Theme.font; font.pixelSize: 13
                color: Pins.has(cellItem.modelData.id) ? Theme.sand : Theme.text
            }
            MouseArea {
                id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (e) => {
                    if (e.button !== Qt.RightButton) { grid.launch(cellItem.modelData); return }
                    const p = mapToItem(grid, e.x, e.y)
                    menu.open(cellItem.modelData, p.x, p.y)
                }
            }
        }
    }
    // the right-click menu of an app
    MouseArea { anchors.fill: parent; visible: menu.visible; acceptedButtons: Qt.AllButtons; onClicked: menu.visible = false }
    Rectangle {
        id: menu
        visible: false
        property var entry: null
        readonly property var items: {
            if (!entry) return []
            const l = [{ label: Pins.has(entry.id) ? Theme.t("Unpin from the dock", "Détacher du dock") : Theme.t("Pin to the dock", "Épingler au dock"), icon: 0xf08d, act: () => Pins.toggle(entry.id) }]
            if (Pins.dgpu) {
                const on = Pins.prefersDgpu(entry)
                l.push({ label: on ? Theme.t("Launch using Integrated Graphics Card", "Lancer avec la carte graphique intégrée") : Theme.t("Launch using Discrete Graphics Card", "Lancer avec la carte graphique dédiée"), icon: 0xf2db,
                         act: () => { Pins.run(entry, !on); grid.launched() } })
            }
            return l
        }
        function open(e, x, y) {
            entry = e
            menu.x = Math.min(x, grid.width - width - 8); menu.y = Math.min(y, grid.height - height - 8)
            visible = true
        }
        width: 280; height: col.implicitHeight + 12
        radius: 14; color: Theme.bg
        border.width: 1; border.color: Qt.rgba(0.84, 0.71, 0.42, 0.45)
        Column {
            id: col
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
            Repeater {
                model: menu.items
                delegate: Rectangle {
                    required property var modelData
                    width: col.width; height: 32; radius: 9
                    color: ia.containsMouse ? Theme.surface2 : "transparent"
                    Row {
                        anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                        spacing: 10
                        Text { text: Theme.ic(modelData.icon); font.family: Theme.icons; font.pixelSize: 13; width: 16; color: Theme.jade
                               anchors.verticalCenter: parent.verticalCenter }
                        Text { text: modelData.label; font.family: Theme.font; font.pixelSize: 12; color: Theme.text
                               anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea { id: ia; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { menu.visible = false; modelData.act() } }
                }
            }
        }
    }

    Text {
        visible: grid.shown.length === 0
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 40 }
        text: Theme.t("No app found", "Aucune application trouvée"); font.family: Theme.font; font.pixelSize: 14; color: Theme.dim
    }
}

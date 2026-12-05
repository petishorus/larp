// The grid of apps (Super+A, the button at the bottom of the dock), filtered by the search of the
// overview. Click or Return: start the app; right click: pin to / unpin from the dock.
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
        readonly property int cols: Math.max(1, Math.min(7, Math.floor(grid.width / 132)))
        width: cols * 132
        anchors { top: parent.top; bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        cellWidth: 132; cellHeight: 122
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
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 16 }
                width: 52; height: 52
                sourceSize.width: 104; sourceSize.height: 104
                source: Quickshell.iconPath(cellItem.modelData.icon, "application-x-executable")
                asynchronous: true
            }
            Text {
                anchors { top: ic.bottom; topMargin: 8; left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10 }
                horizontalAlignment: Text.AlignHCenter
                text: cellItem.modelData.name
                elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.Wrap
                font.family: Theme.font; font.pixelSize: 12
                color: Pins.has(cellItem.modelData.id) ? Theme.sand : Theme.text
            }
            MouseArea {
                id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (e) => e.button === Qt.RightButton ? Pins.toggle(cellItem.modelData.id) : grid.launch(cellItem.modelData)
            }
        }
    }
    Text {
        visible: grid.shown.length === 0
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 40 }
        text: "No app found"; font.family: Theme.font; font.pixelSize: 14; color: Theme.dim
    }
}

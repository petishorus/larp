// The dock on the left, as on Ubuntu, and the taskbar at the same time: the pinned apps, then the
// other open apps, and the apps grid at the bottom. A dot per open window (gold: the active one).
//   click         an app with no window: start it; its active window: hide it (like Windows);
//                 else bring its window to the front (again: the next one of the same app)
//   middle click  a new window of the app
//   right click   its windows, new window, pin / unpin, close
// Nothing polls: the list follows Wayland's toplevel events.
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

PanelWindow {
    id: dock
    signal showApps()
    property bool appsOpen: false

    anchors { top: true; bottom: true; left: true }
    // flush with the left edge, from the bar to the bottom, as on Ubuntu
    implicitWidth: 52
    color: "transparent"
    WlrLayershell.namespace: "naka-dock"
    WlrLayershell.layer: WlrLayer.Top

    readonly property int cell: 46
    readonly property var ignored: ["naka-calendar", "Nakaniwa Calendar"]

    // the windows hidden by Nakaniwa (minimize button, Super+H, a click on the active app): dim dots
    readonly property var hidden: Hyprland.toplevels.values
        .filter(t => t.workspace && t.workspace.name === "special:hidden" && t.wayland).map(t => t.wayland)

    // one entry per app: { id, entry, windows: [Toplevel], pinned }
    property var apps: []
    function rebuild() {
        const list = []
        const byId = {}
        for (const id of Pins.ids) {
            const e = DesktopEntries.byId(id)
            const a = { id: id, entry: e, windows: [], pinned: true }
            list.push(a); byId[id] = a
        }
        for (const t of ToplevelManager.toplevels.values) {
            if (!t.appId || dock.ignored.indexOf(t.appId) >= 0) continue
            const e = DesktopEntries.heuristicLookup(t.appId)
            const id = e ? e.id : t.appId
            let a = byId[id]
            if (!a) { a = { id: id, entry: e, windows: [], pinned: false }; list.push(a); byId[id] = a }
            a.windows.push(t)
        }
        apps = list
    }
    Connections { target: ToplevelManager.toplevels; function onValuesChanged() { dock.rebuild() } }
    Connections { target: Pins; function onIdsChanged() { dock.rebuild() } }
    Connections { target: DesktopEntries; function onApplicationsChanged() { dock.rebuild() } }
    Component.onCompleted: rebuild()

    function launch(a) {
        if (a.entry) Pins.run(a.entry)
        else Quickshell.execDetached(["sh", "-c", a.id])
    }
    function click(a) {
        const w = a.windows
        if (w.length === 0) { launch(a); return }
        const i = w.findIndex(t => t.activated)
        if (i >= 0 && w.length === 1) { w[i].minimized = true; return }   // hide, like Windows
        w[(i + 1) % w.length].activate()                                  // next window of the app
    }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: 0
        color: Theme.bg
        border.width: 0
        // a thin line on its right edge, like the gold line under the bar
        Rectangle { anchors { top: parent.top; bottom: parent.bottom; right: parent.right } width: 1; color: Qt.rgba(0.84, 0.71, 0.42, 0.28) }

        // in a window too low for all the apps, the wheel scrolls them and the active one is in sight
        Flickable {
            id: list
            anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: 8 }
            width: dock.width; height: Math.min(contentHeight, Math.max(dock.cell, gridButton.y - y - 8))
            contentWidth: width; contentHeight: column.implicitHeight
            interactive: contentHeight > height; clip: interactive
            boundsBehavior: Flickable.StopAtBounds
            readonly property int current: dock.apps.findIndex(a => a.windows.some(t => t.activated))
            function reveal() {
                const top = current < 0 ? contentY : current * (dock.cell + column.spacing)
                contentY = Math.max(0, Math.min(contentHeight - height, Math.max(top + dock.cell - height, Math.min(contentY, top))))
            }
            onCurrentChanged: reveal()
            onHeightChanged: reveal()
            onContentHeightChanged: reveal()
            Column {
                id: column
                x: (list.width - width) / 2
                spacing: 4
                Repeater {
                    model: dock.apps
                    delegate: DockItem {
                        required property var modelData
                        app: modelData
                        hidden: dock.hidden
                        size: dock.cell
                        onActivated: dock.click(modelData)
                        onLaunchRequested: dock.launch(modelData)
                        onMenuRequested: (item) => menu.openFor(modelData, item)
                        onHovered: (item, on) => on ? tip.show(modelData, item) : tip.hide()
                    }
                }
            }
        }

        // the apps grid (Super+A), at the bottom as on Ubuntu
        Rectangle {
            id: gridButton
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 8 }
            width: dock.cell; height: dock.cell; radius: 12
            color: dock.appsOpen ? Qt.rgba(0.84, 0.71, 0.42, 0.22) : (ga.containsMouse ? Theme.surface2 : "transparent")
            Text {
                anchors.centerIn: parent
                text: Theme.ic(0xf003b); font.family: Theme.icons; font.pixelSize: 20
                color: dock.appsOpen ? Theme.gold : Theme.text
            }
            MouseArea { id: ga; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: dock.showApps() }
        }
    }

    // the name of the app under the mouse
    PopupWindow {
        id: tip
        property string label: ""
        property Item at: null
        function show(a, item) { label = a.entry ? a.entry.name : a.id; at = item; visible = true }
        function hide() { visible = false }
        anchor.item: at ?? card
        anchor.edges: Edges.Right
        anchor.gravity: Edges.Right
        anchor.margins.left: 10
        implicitWidth: tipText.implicitWidth + 22
        implicitHeight: 30
        color: "transparent"
        Rectangle {
            anchors.fill: parent; radius: 9; color: Theme.bg
            border.width: 1; border.color: Qt.rgba(0.84, 0.71, 0.42, 0.45)
            Text { id: tipText; anchors.centerIn: parent; text: tip.label; font.family: Theme.font; font.pixelSize: 12; color: Theme.bright }
        }
    }

    DockMenu { id: menu; dock: dock; onRunRequested: (a) => dock.launch(a) }
}

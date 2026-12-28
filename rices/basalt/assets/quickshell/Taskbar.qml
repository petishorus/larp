// The only bar of Basalt, at the bottom, edge to edge: the Nakaniwa button (Activities), the numbered
// desktops, the apps with the title of their window, then what is playing, the tray, sound,
// notifications, the clock and power. One accent, ember: what is active, nothing else.
//   an app: click starts it, brings its window back, or hides the active one; middle click: a new
//   window; right click: its windows, pin / unpin, close
// Nothing polls: Wayland's and Hyprland's events, and a clock that ticks once a minute.
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import QtQuick

PanelWindow {
    id: bar
    signal showApps()
    signal showOverview()
    signal showControl()
    signal showDates()
    property bool appsOpen: false

    anchors { bottom: true; left: true; right: true }
    implicitHeight: 40
    color: Theme.bg
    WlrLayershell.namespace: "naka-dock"
    WlrLayershell.layer: WlrLayer.Top

    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"
    function run(args) { Quickshell.execDetached(args) }
    readonly property int activeWs: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    readonly property var player: Mpris.players.values.find(p => !((p.dbusName || "") + (p.identity || "")).includes("playerctl")) ?? null
    SystemClock { id: clock; precision: SystemClock.Minutes }

    Rectangle { anchors { top: parent.top; left: parent.left; right: parent.right } height: 1; color: Theme.line; z: 2 }

    // --- left: Activities, the desktops, the apps ---------------------------------------------
    Row {
        id: leftSide
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        Rectangle {
            width: 48; height: parent.height
            color: la.containsMouse ? Theme.accentSoft : Theme.accent
            Text { anchors.centerIn: parent; text: Theme.ic(0xf303); font.family: Theme.icons; font.pixelSize: 17; color: Theme.textOnAccent }
            MouseArea { id: la; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: (e) => e.button === Qt.RightButton ? bar.run([bar.bin + "naka-menu"]) : bar.showOverview() }
        }
        Item { width: 8; height: 1 }
        Repeater {
            model: 4
            delegate: Item {
                id: ws
                required property int index
                readonly property int number: index + 1
                readonly property bool active: bar.activeWs === number
                readonly property bool busy: Hyprland.toplevels.values.some(t => t.workspace && t.workspace.id === number)
                width: 28; height: parent.height
                Text {
                    anchors.centerIn: parent
                    text: ws.number; font.family: Theme.font; font.pixelSize: 12
                    font.weight: ws.active ? Font.Bold : Font.Normal
                    color: ws.active ? Theme.bright : (wa.containsMouse || ws.busy ? Theme.dim : Theme.line)
                }
                Rectangle { visible: ws.active; anchors { top: parent.top; horizontalCenter: parent.horizontalCenter } width: 16; height: 2; color: Theme.accent }
                MouseArea { id: wa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: (e) => bar.run([bar.bin + "naka-windows", e.button === Qt.RightButton ? "ws-send" : "ws-go", String(ws.number)]) }
            }
        }
        Item { width: 17; height: parent.height
               Rectangle { anchors.centerIn: parent; width: 1; height: 16; color: Theme.line } }
        Repeater {
            model: Apps.list
            delegate: Rectangle {
                id: task
                required property var modelData
                readonly property var windows: modelData.windows
                readonly property var front: windows.find(t => t.activated) ?? null
                readonly property var shown: front ?? (windows.length ? windows[0] : null)
                readonly property bool away: shown !== null && Apps.hidden.indexOf(shown) >= 0
                readonly property real room: (bar.width - 48 - 137 - rightSide.width - 60) / Math.max(1, Apps.list.length)
                width: shown ? Math.min(210, Math.max(44, room)) : 44
                height: parent.height
                color: front ? Theme.surface : (ta.containsMouse ? Theme.surface2 : "transparent")
                Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Image {
                    id: ti
                    anchors { left: parent.left; leftMargin: 11; verticalCenter: parent.verticalCenter }
                    width: 22; height: 22; sourceSize.width: 44; sourceSize.height: 44
                    source: Apps.icon(task.modelData); asynchronous: true
                    opacity: task.away ? 0.5 : 1
                }
                Text {
                    visible: task.shown !== null && task.width > 90
                    anchors { left: ti.right; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    elide: Text.ElideRight
                    text: task.shown ? (task.shown.title || Apps.name(task.modelData)) : ""
                    font.family: Theme.font; font.pixelSize: 11
                    color: task.front ? Theme.bright : (task.away ? Theme.mute : Theme.dim)
                }
                Rectangle {
                    visible: task.windows.length > 0
                    anchors { top: parent.top; left: parent.left; right: parent.right }
                    height: task.front ? 2 : 1
                    color: task.front ? Theme.accent : Theme.mute
                }
                MouseArea {
                    id: ta
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    onClicked: (e) => {
                        if (e.button === Qt.MiddleButton) Apps.launch(task.modelData)
                        else if (e.button === Qt.RightButton) menu.openFor(task.modelData, task)
                        else { menu.close(); Apps.click(task.modelData) }
                    }
                }
            }
        }
        BarButton { icon: 0xf003b; tint: bar.appsOpen ? Theme.accent : Theme.dim; onClicked: bar.showApps() }
    }

    // --- right: playing, tray, sound, notifications, clock, power -----------------------------
    Row {
        id: rightSide
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
        Text {
            visible: bar.player !== null
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 220); rightPadding: 14; elide: Text.ElideRight
            text: bar.player ? Theme.ic(bar.player.isPlaying ? 0xf04b : 0xf04c) + "  " + (bar.player.trackTitle || bar.player.identity) : ""
            font.family: Theme.font; font.pixelSize: 11; color: Theme.dim
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: bar.player.togglePlaying() }
        }
        Tray { anchors.verticalCenter: parent.verticalCenter; rightPadding: 8 }
        BarButton {
            icon: 0xf028
            onClicked: bar.showControl()
            onMiddleClicked: bar.run(["pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle"])
            onRightClicked: bar.run(["pavucontrol"])
            onWheeled: (up) => bar.run(["pactl", "set-sink-volume", "@DEFAULT_SINK@", up ? "+5%" : "-5%"])
        }
        BarButton {
            icon: 0xf0f3
            onClicked: bar.showDates()
            onMiddleClicked: bar.run([bar.bin + "naka-notify", "dnd"])
            onRightClicked: bar.run([bar.bin + "naka-notify", "history"])
        }
        Rectangle {
            width: dates.implicitWidth + 24; height: parent.height
            color: ca.containsMouse ? Theme.surface2 : "transparent"
            Row {
                id: dates
                anchors.centerIn: parent; spacing: 10
                Text { text: clock.date.toLocaleDateString(Qt.locale(), "ddd d MMM"); font.family: Theme.font; font.pixelSize: 12; color: Theme.dim }
                Text { text: Qt.formatTime(clock.date, "HH:mm"); font.family: Theme.font; font.pixelSize: 12; font.weight: Font.Bold; color: Theme.bright }
            }
            MouseArea { id: ca; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bar.showDates() }
        }
        BarButton { icon: 0xf011; onClicked: bar.showControl(); onRightClicked: bar.run([bar.bin + "naka-menu", "power"]) }
        Item { width: 4; height: 1 }
    }

    DockMenu { id: menu; dock: bar; onRunRequested: (a) => Apps.launch(a) }
}

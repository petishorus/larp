// The rail: one floating capsule of dusk glass on the left, and the only bar of Vesper. From top to
// bottom: Activities, the desktops, the apps (pinned and open), the apps grid, the tray, quick
// settings and the time.
//   an app: click starts it, brings its window back, or hides the active one; middle click: a new
//   window; right click: its windows, pin / unpin, close
// Nothing polls: Wayland's and Hyprland's events, and a clock that ticks once a minute.
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

PanelWindow {
    id: rail
    signal showApps()
    signal showOverview()
    signal showControl()
    signal showDates()
    property bool appsOpen: false

    anchors { top: true; bottom: true; left: true }
    margins { top: 14; bottom: 14; left: 14 }
    implicitWidth: 62
    color: "transparent"
    WlrLayershell.namespace: "naka-dock"
    WlrLayershell.layer: WlrLayer.Top

    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"
    function run(args) { Quickshell.execDetached(args) }
    readonly property int activeWs: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    SystemClock { id: clock; precision: SystemClock.Minutes }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: width / 2
        color: Theme.glass
        border.width: 1; border.color: Qt.rgba(1, 0.85, 0.75, 0.16)

        Column {
            id: upper
            anchors { top: parent.top; topMargin: 8; horizontalCenter: parent.horizontalCenter }
            spacing: 14
            // Activities: the Nakaniwa logo, a small sun
            Rectangle {
                width: 46; height: 46; radius: 23
                anchors.horizontalCenter: parent.horizontalCenter
                gradient: Gradient {
                    GradientStop { position: 0; color: la.containsMouse ? Theme.accentSoft : Theme.accent }
                    GradientStop { position: 1; color: Theme.second }
                }
                Text { anchors.centerIn: parent; text: Theme.ic(0xf303); font.family: Theme.icons; font.pixelSize: 19; color: Theme.textOnAccent }
                MouseArea { id: la; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: (e) => e.button === Qt.RightButton ? rail.run([rail.bin + "naka-menu"]) : rail.showOverview() }
            }
            // the desktops: the current one is a small bar of light
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 2
                Repeater {
                    model: 4
                    delegate: Item {
                        id: ws
                        required property int index
                        readonly property int number: index + 1
                        readonly property bool active: rail.activeWs === number
                        readonly property bool busy: Hyprland.toplevels.values.some(t => t.workspace && t.workspace.id === number)
                        width: 40; height: active ? 28 : 14
                        Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        Rectangle {
                            anchors.centerIn: parent
                            width: 6; height: ws.active ? 22 : 6; radius: 3
                            color: ws.active ? Theme.accent : (wa.containsMouse || ws.busy ? Theme.dim : Theme.line)
                            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        }
                        MouseArea { id: wa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onClicked: (e) => rail.run([rail.bin + "naka-windows", e.button === Qt.RightButton ? "ws-send" : "ws-go", String(ws.number)]) }
                    }
                }
            }
            // the apps: in a window too low for all of them, the wheel scrolls and the active one is in sight
            Flickable {
                id: appList
                anchors.horizontalCenter: parent.horizontalCenter
                width: rail.width
                height: Math.min(contentHeight, Math.max(46, lower.y - upper.y - y - 12))
                contentWidth: width; contentHeight: appColumn.implicitHeight
                interactive: contentHeight > height; clip: interactive
                boundsBehavior: Flickable.StopAtBounds
                readonly property int current: Apps.list.findIndex(a => a.windows.some(t => t.activated))
                function reveal() {
                    const top = current < 0 ? contentY : current * 52
                    contentY = Math.max(0, Math.min(contentHeight - height, Math.max(top + 46 - height, Math.min(contentY, top))))
                }
                onCurrentChanged: reveal()
                onHeightChanged: reveal()
                onContentHeightChanged: reveal()
                Column {
                    id: appColumn
                    x: (appList.width - width) / 2
                    spacing: 6
                    Repeater {
                        model: Apps.list
                        delegate: RailItem {
                            required property var modelData
                            app: modelData
                            onActivated: { menu.close(); Apps.click(modelData) }
                            onLaunchRequested: Apps.launch(modelData)
                            onMenuRequested: (item) => menu.openFor(modelData, item)
                            onHovered: (item, on) => on ? tip.show(modelData, item) : tip.hide()
                        }
                    }
                }
            }
        }

        Column {
            id: lower
            anchors { bottom: parent.bottom; bottomMargin: 20; horizontalCenter: parent.horizontalCenter }
            spacing: 6
            Tray { anchors.horizontalCenter: parent.horizontalCenter; bottomPadding: 8 }
            RailButton { icon: 0xf003b; on: rail.appsOpen; onClicked: rail.showApps() }
            RailButton {
                icon: 0xf1de
                onClicked: rail.showControl()
                onMiddleClicked: rail.run(["pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle"])
                onRightClicked: rail.run([rail.bin + "naka-menu", "power"])
                onWheeled: (up) => rail.run(["pactl", "set-sink-volume", "@DEFAULT_SINK@", up ? "+5%" : "-5%"])
            }
            Item {
                width: 46; height: time.implicitHeight + 8
                Column {
                    id: time
                    anchors.centerIn: parent
                    spacing: -3
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatTime(clock.date, "HH")
                           font.family: Theme.font; font.pixelSize: 19; font.weight: Font.DemiBold; color: Theme.bright }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatTime(clock.date, "mm")
                           font.family: Theme.font; font.pixelSize: 19; font.weight: Font.Light; color: Theme.accent }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: rail.showDates() }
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
        anchor.edges: Edges.Right
        anchor.gravity: Edges.Right
        anchor.margins.left: 14
        implicitWidth: tipText.implicitWidth + 26
        implicitHeight: 32
        color: "transparent"
        Rectangle {
            anchors.fill: parent; radius: 16; color: Theme.bg
            border.width: 1; border.color: Theme.line
            Text { id: tipText; anchors.centerIn: parent; text: tip.label; font.family: Theme.font; font.pixelSize: 12; color: Theme.bright }
        }
    }

    DockMenu { id: menu; dock: rail; onRunRequested: (a) => Apps.launch(a) }
}

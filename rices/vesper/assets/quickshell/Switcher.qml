// The window switcher, as on GNOME (Alt+Tab): the windows of the current desktop, and the hidden
// ones, in the order they were last used, each with its picture and its app's icon. Hold Alt and
// press Tab (Shift+Tab: back), let go of Alt to go to the window. Escape: stay where you were;
// a click on a window: go to it.
// Hyprland binds Alt+Tab to the global shortcuts quickshell:switcher-next / switcher-prev and
// sends switcher-commit when Alt is let go (hyprland.lua, when the rice sets _G.naka_switcher);
// this window also sees that release itself, as it has the keyboard while it is open. It exists only while open (LazyLoader). The pictures
// are taken once, when it opens: on WSL they come after a moment, the icon shows until then.
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

PanelWindow {
    id: sw
    property int index: 1
    signal closeRequested()
    signal picked(var toplevel)       // the shell closes the switcher, then goes to it

    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "naka-switcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    implicitWidth: Math.min(card.implicitWidth, (screen ? screen.width : 1440) - 80)
    implicitHeight: card.implicitHeight

    readonly property int activeWs: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    // last used first (Hyprland's focus history); the hidden windows after the others
    readonly property var wins: Hyprland.toplevels.values
        .filter(t => t.wayland && t.workspace && (t.workspace.id === activeWs || t.workspace.name === "special:hidden"))
        .sort((a, b) => order(a) - order(b))
    property var recent: []                     // addresses, last used first (the shell keeps it)
    function order(t) {
        let h = recent.indexOf(t.address)
        if (h < 0) { const o = t.lastIpcObject; h = 100 + (o && o.focusHistoryID !== undefined ? o.focusHistoryID : 400) }
        return (t.workspace.name === "special:hidden" ? 1000 : 0) + h
    }
    readonly property int current: wins.length ? ((index % wins.length) + wins.length) % wins.length : 0

    function step(d) { index = current + d }
    function choose(i) { sw.picked(wins[i] || null) }
    function commit() { choose(current) }

    Component.onCompleted: { Hyprland.refreshToplevels(); keys.forceActiveFocus() }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onReleased: (e) => { if (e.key === Qt.Key_Alt) sw.commit() }
        Keys.onPressed: (e) => {
            if (e.key === Qt.Key_Escape) sw.closeRequested()
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) sw.commit()
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Tab) sw.step(1)
            else if (e.key === Qt.Key_Left || e.key === Qt.Key_Backtab) sw.step(-1)
            else return
            e.accepted = true
        }
    }

    Rectangle {
        id: card
        anchors.fill: parent
        implicitWidth: row.implicitWidth + 40
        implicitHeight: row.implicitHeight + label.implicitHeight + 50
        radius: 30
        color: Theme.bg
        border.width: 1; border.color: Theme.line
        opacity: 0       // shown after a moment, as on GNOME: a quick Alt+Tab does not flash it
        Timer { interval: 90; running: true; onTriggered: card.opacity = 1 }
        Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        Text {
            visible: sw.wins.length === 0
            anchors.centerIn: parent
            text: Theme.t("No window", "Aucune fenêtre"); font.family: Theme.font; font.pixelSize: 14; color: Theme.dim
        }

        Row {
            id: row
            anchors { top: parent.top; topMargin: 20; horizontalCenter: parent.horizontalCenter }
            spacing: 14
            Repeater {
                model: sw.wins
                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property var o: modelData.lastIpcObject
                    readonly property real ratio: o && o.size ? o.size[0] / Math.max(1, o.size[1]) : 1.6
                    readonly property bool sel: index === sw.current
                    readonly property var entry: modelData.wayland ? DesktopEntries.heuristicLookup(modelData.wayland.appId) : null
                    width: Math.round(Math.min(220, 136 * ratio)) + 16
                    height: 136 + 16

                    Rectangle {      // the selection, as GNOME draws it: a soft rounded square behind
                        anchors.fill: parent
                        radius: 19
                        color: cell.sel ? Qt.rgba(1.00, 0.70, 0.42, 0.16) : (hover.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent")
                        border.width: cell.sel ? 2 : 0; border.color: Qt.rgba(1.00, 0.70, 0.42, 0.75)
                    }
                    Item {
                        id: picArea
                        anchors { fill: parent; margins: 8 }
                        ScreencopyView {
                            id: pic
                            anchors.centerIn: parent
                            width: Math.min(parent.width, parent.height * cell.ratio)
                            height: width / cell.ratio
                            captureSource: cell.modelData.wayland
                            live: false
                            opacity: hasContent ? (cell.modelData.workspace && cell.modelData.workspace.name === "special:hidden" ? 0.55 : 1) : 0
                            Behavior on opacity { NumberAnimation { duration: 150 } }
                        }
                        Rectangle {  // until the picture comes
                            visible: !pic.hasContent
                            anchors.fill: pic
                            radius: 8; color: Theme.surface; border.width: 1; border.color: Theme.line
                        }
                    }
                    Image {          // the app's icon, over the bottom of the picture (GNOME)
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: pic.hasContent ? 4 : (parent.height - height) / 2 }
                        width: pic.hasContent ? 40 : 56; height: width
                        sourceSize.width: 112; sourceSize.height: 112
                        source: Quickshell.iconPath(cell.entry ? cell.entry.icon : "", "application-x-executable")
                    }
                    MouseArea {
                        id: hover
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: sw.choose(cell.index)
                    }
                }
            }
        }

        Text {           // the title of the chosen window
            id: label
            anchors { top: row.bottom; topMargin: 12; horizontalCenter: parent.horizontalCenter }
            width: Math.min(implicitWidth, row.width)
            elide: Text.ElideRight
            text: sw.wins.length ? (sw.wins[sw.current].title || "") : ""
            font.family: Theme.font; font.pixelSize: 14; font.weight: Font.Medium; color: Theme.bright
        }
    }
}

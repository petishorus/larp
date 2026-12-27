// The date menu, as on GNOME (a click on the clock, Super+M): the notifications on the left,
// with Do Not Disturb and Clear under them, the date and a month calendar on the right.
// The notifications are mako's: the past ones (makoctl history), and those on screen, which go
// there while it is open (GNOME hides its banners then). Read when it opens, then every 2 s.
// "Clear" and the crosses hide them here (~/.cache/wsl-desktop/notify-cleared: mako's pid, then
// their ids, which start again with mako): mako keeps no way to empty its history.
// Escape or a click elsewhere closes it.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

PanelWindow {
    id: menu
    signal closeRequested()

    anchors { bottom: true; left: true }
    margins { bottom: 14; left: 12 }
    exclusionMode: ExclusionMode.Normal          // beside the rail, reserves no room
    implicitWidth: 748
    implicitHeight: 452
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "larp-datemenu"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    HyprlandFocusGrab { windows: [menu]; active: true; onCleared: menu.closeRequested() }

    readonly property string cleared: Quickshell.env("HOME") + "/.cache/wsl-desktop/notify-cleared"
    property var items: []          // newest first: { id, app, icon, summary, body, urgency, live }
    property var hiddenIds: []
    property string makoPid: ""
    property bool dnd: false
    property date now: new Date()

    function sh(cmd) { Quickshell.execDetached(["sh", "-c", cmd]) }

    Process {
        id: probe
        running: true
        command: ["sh", "-c",
            "makoctl dismiss -a 2>/dev/null; " +      // no banner over the menu, as on GNOME: into the list
            "echo \"dnd=$(makoctl mode 2>/dev/null | grep -cx do-not-disturb)\"; " +
            "echo \"mako=$(pgrep -xo mako)\"; echo \"cleared=$(tr '\\n' ' ' < " + menu.cleared + " 2>/dev/null)\"; " +
            "echo live; makoctl list -j 2>/dev/null | tr -d '\\n'; echo; echo past; makoctl history -j 2>/dev/null | tr -d '\\n'; echo"]
        stdout: StdioCollector { onStreamFinished: menu.parse(this.text) }
    }
    Timer { interval: 2000; running: true; repeat: true; onTriggered: { menu.now = new Date(); probe.running = true } }

    function parse(t) {
        const l = t.split("\n")
        let live = [], past = []
        for (let i = 0; i < l.length; i++) {
            if (l[i].startsWith("dnd=")) menu.dnd = l[i] !== "dnd=0"
            else if (l[i].startsWith("mako=")) menu.makoPid = l[i].slice(5)
            else if (l[i].startsWith("cleared=")) {      // only if mako has not started again since
                const f = l[i].slice(8).trim().split(/\s+/).filter(s => s)
                menu.hiddenIds = f[0] === "pid:" + menu.makoPid ? f.slice(1).map(Number) : []
            }
            else if (l[i] === "live") { try { live = JSON.parse(l[i + 1] || "[]") } catch (e) {} }
            else if (l[i] === "past") { try { past = JSON.parse(l[i + 1] || "[]") } catch (e) {} }
        }
        const seen = {}, out = []
        for (const [list, isLive] of [[live, true], [past, false]])
            for (const n of list) {
                if (seen[n.id] || menu.hiddenIds.indexOf(n.id) >= 0) continue
                seen[n.id] = true
                out.push({ id: n.id, app: n.app_name || "", icon: n.app_icon || n.desktop_entry || "",
                           summary: n.summary || "", body: n.body || "", urgency: n.urgency, live: isLive })
            }
        out.sort((a, b) => b.id - a.id)
        menu.items = out
    }
    function hide(ids) {
        const all = menu.hiddenIds.concat(ids).slice(-200)
        menu.hiddenIds = all
        menu.items = menu.items.filter(n => ids.indexOf(n.id) < 0)
        sh("mkdir -p ~/.cache/wsl-desktop; printf '%s\\n' pid:" + menu.makoPid + " " + all.join(" ") + " > " + menu.cleared + "; " +
           ids.map(i => "makoctl dismiss -n " + i + " 2>/dev/null").join("; "))
    }
    function iconFor(n) {
        const e = DesktopEntries.heuristicLookup(n.icon || n.app)
        if (e && e.icon) return Quickshell.iconPath(e.icon, true)
        if (n.icon.startsWith("/")) return "file://" + n.icon
        return Quickshell.iconPath(n.icon || "", "dialog-information")
    }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: 20
        color: Theme.bg
        border.width: 1; border.color: Theme.line
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        focus: true
        Keys.onEscapePressed: menu.closeRequested()

        RowLayout {
            anchors { fill: parent; margins: 14 }
            spacing: 14

            // --- the notifications ---------------------------------------------------------
            ColumnLayout {
                Layout.preferredWidth: 400
                Layout.fillHeight: true
                spacing: 10

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    ColumnLayout {      // nothing to show
                        anchors.centerIn: parent
                        visible: menu.items.length === 0
                        spacing: 10
                        Text { Layout.alignment: Qt.AlignHCenter; text: Theme.ic(0xf009a); font.family: Theme.icons; font.pixelSize: 54; color: Theme.mute }
                        Text { Layout.alignment: Qt.AlignHCenter; text: Theme.t("No Notifications", "Aucune notification"); font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold; color: Theme.dim }
                    }
                    ListView {
                        id: list
                        anchors.fill: parent
                        clip: true
                        spacing: 8
                        model: menu.items
                        boundsBehavior: Flickable.StopAtBounds
                        delegate: Rectangle {
                            id: note
                            required property var modelData
                            width: list.width
                            height: Math.max(64, col.implicitHeight + 24)
                            radius: 19
                            color: hover.containsMouse ? Theme.surface2 : Theme.surface
                            border.width: 1
                            border.color: modelData.urgency === "critical" ? Theme.red : Theme.line
                            MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true }
                            Image {
                                id: ico
                                anchors { left: parent.left; leftMargin: 12; top: parent.top; topMargin: 12 }
                                width: 36; height: 36; sourceSize.width: 72; sourceSize.height: 72
                                source: menu.iconFor(note.modelData)
                            }
                            ColumnLayout {
                                id: col
                                anchors { left: ico.right; leftMargin: 12; right: parent.right; rightMargin: 38; top: parent.top; topMargin: 12 }
                                spacing: 2
                                Text { Layout.fillWidth: true; text: note.modelData.app; elide: Text.ElideRight
                                       font.family: Theme.font; font.pixelSize: 11; color: Theme.dim }
                                Text { Layout.fillWidth: true; text: note.modelData.summary; elide: Text.ElideRight; textFormat: Text.PlainText
                                       font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.bright }
                                Text { Layout.fillWidth: true; visible: text.length > 0; text: note.modelData.body; wrapMode: Text.Wrap
                                       maximumLineCount: 3; elide: Text.ElideRight; textFormat: Text.StyledText
                                       font.family: Theme.font; font.pixelSize: 12; color: Theme.text }
                            }
                            Rectangle {     // the cross, under the mouse
                                visible: hover.containsMouse || x_.containsMouse
                                anchors { right: parent.right; top: parent.top; margins: 10 }
                                width: 22; height: 22; radius: 15
                                color: x_.containsMouse ? Theme.line : "transparent"
                                Text { anchors.centerIn: parent; text: Theme.ic(0xf00d); font.family: Theme.icons; font.pixelSize: 11; color: Theme.text }
                                MouseArea { id: x_; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: menu.hide([note.modelData.id]) }
                            }
                        }
                    }
                }

                // Do Not Disturb and Clear, as under GNOME's list
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: Theme.t("Do Not Disturb", "Ne pas déranger"); font.family: Theme.font; font.pixelSize: 13; color: Theme.text }
                    Rectangle {     // a switch
                        width: 42; height: 24; radius: 16
                        color: menu.dnd ? Theme.second : Theme.surface2
                        border.width: 1; border.color: menu.dnd ? Theme.second : Theme.line
                        Rectangle { width: 18; height: 18; radius: 12; y: 3; x: menu.dnd ? 21 : 3; color: Theme.bright
                                    Behavior on x { NumberAnimation { duration: 120 } } }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { menu.dnd = !menu.dnd; menu.sh("~/.local/bin/larp-notify dnd") } }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        visible: menu.items.length > 0
                        width: clearText.implicitWidth + 28; height: 30; radius: 20
                        color: clearArea.containsMouse ? Theme.line : Theme.surface2
                        Text { id: clearText; anchors.centerIn: parent; text: Theme.t("Clear", "Effacer"); font.family: Theme.font; font.pixelSize: 13; color: Theme.bright }
                        MouseArea { id: clearArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: menu.hide(menu.items.map(n => n.id)) }
                    }
                }
            }

            Rectangle { Layout.fillHeight: true; Layout.preferredWidth: 1; color: Theme.line }

            // --- the date and the calendar ---------------------------------------------------
            ColumnLayout {
                id: cal
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6
                property int month: menu.now.getMonth()
                property int year: menu.now.getFullYear()
                function shift(d) { let m = month + d, y = year; if (m < 0) { m = 11; y-- } else if (m > 11) { m = 0; y++ } month = m; year = y }

                Text { text: menu.now.toLocaleDateString(Qt.locale(), "dddd"); font.family: Theme.font; font.pixelSize: 13; color: Theme.dim }
                Text { text: menu.now.toLocaleDateString(Qt.locale(), "d MMMM yyyy"); font.family: Theme.font; font.pixelSize: 19; font.weight: Font.DemiBold; color: Theme.bright }
                Item { Layout.preferredHeight: 6 }
                RowLayout {
                    Layout.fillWidth: true
                    Rectangle {
                        width: 28; height: 28; radius: 19; color: prevA.containsMouse ? Theme.surface2 : "transparent"
                        Text { anchors.centerIn: parent; text: Theme.ic(0xf053); font.family: Theme.icons; font.pixelSize: 11; color: Theme.text }
                        MouseArea { id: prevA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: cal.shift(-1) }
                    }
                    Text {
                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                        text: new Date(cal.year, cal.month, 1).toLocaleDateString(Qt.locale(), cal.year === menu.now.getFullYear() ? "MMMM" : "MMMM yyyy")
                        font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold; color: Theme.accentSoft
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor   // back to today
                                    onClicked: { cal.month = menu.now.getMonth(); cal.year = menu.now.getFullYear() } }
                    }
                    Rectangle {
                        width: 28; height: 28; radius: 19; color: nextA.containsMouse ? Theme.surface2 : "transparent"
                        Text { anchors.centerIn: parent; text: Theme.ic(0xf054); font.family: Theme.icons; font.pixelSize: 11; color: Theme.text }
                        MouseArea { id: nextA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: cal.shift(1) }
                    }
                }
                DayOfWeekRow {
                    Layout.fillWidth: true
                    locale: grid.locale
                    delegate: Text {
                        required property string shortName
                        text: shortName.slice(0, 1)
                        horizontalAlignment: Text.AlignHCenter
                        font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.dim
                    }
                }
                MonthGrid {
                    id: grid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    month: cal.month
                    year: cal.year
                    locale: Qt.locale()
                    delegate: Item {
                        id: day
                        required property var model
                        readonly property bool today: model.today
                        implicitHeight: 34
                        Rectangle {
                            anchors.centerIn: parent
                            width: 32; height: 32; radius: 22
                            color: day.today ? Theme.accent : (dayA.containsMouse ? Theme.surface2 : "transparent")
                        }
                        Text {
                            anchors.centerIn: parent
                            text: day.model.day
                            font.family: Theme.font; font.pixelSize: 13; font.weight: day.today ? Font.Bold : Font.Normal
                            color: day.today ? Theme.textOnAccent : (day.model.month === grid.month ? Theme.text : Theme.mute)
                        }
                        MouseArea { id: dayA; anchors.fill: parent; hoverEnabled: true }
                    }
                }
            }
        }
    }
}

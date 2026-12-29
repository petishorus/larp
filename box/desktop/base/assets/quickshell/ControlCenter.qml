// The control center: the time, quick apps, sound, toggles, what is playing, the system, power.
// Escape or a click elsewhere closes it.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: panel
    signal closeRequested()

    anchors { top: true; right: true }
    margins { top: 8; right: 14 }
    exclusionMode: ExclusionMode.Normal          // below the bar, reserves no room
    implicitWidth: 384
    implicitHeight: body.implicitHeight + 36
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "naka-control"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    HyprlandFocusGrab { windows: [panel]; active: true; onCleared: panel.closeRequested() }

    readonly property string home: Quickshell.env("HOME")
    function run(cmd) { Quickshell.execDetached(["sh", "-c", cmd]) }
    function runAndClose(cmd) { panel.closeRequested(); run("sleep 0.25; " + cmd) }

    // --- state read when the panel opens (and every 2 s while it stays open) -----------------
    property int volume: 0
    property bool muted: false
    property bool dnd: false
    property bool nightLight: false
    property bool tiled: false
    property real cpu: 0
    property real mem: 0
    property string memText: ""
    property real disk: 0
    property string diskText: ""
    property string uptime: ""
    property var lastCpu: null
    property string host: ""

    Process {
        id: probe
        running: true
        command: ["sh", "-c",
            "pactl get-sink-volume @DEFAULT_SINK@ 2>/dev/null | grep -o '[0-9]*%' | head -1; " +
            "pactl get-sink-mute @DEFAULT_SINK@ 2>/dev/null; " +
            "echo dnd=$(makoctl mode 2>/dev/null | grep -cx do-not-disturb); " +
            "echo night=$(grep -cx night_light=1 ~/.config/nakaniwa/full/settings.env 2>/dev/null); " +
            "echo windows=$(cat ~/.config/nakaniwa/full/windows 2>/dev/null); " +
            "head -1 /proc/stat; grep -E '^(MemTotal|MemAvailable):' /proc/meminfo; " +
            "echo disk $(df -P / | tail -1); cut -d' ' -f1 /proc/uptime; echo host=$(uname -n)"]
        stdout: StdioCollector { onStreamFinished: panel.parse(this.text) }
    }
    Timer { interval: 2000; running: true; repeat: true; onTriggered: probe.running = true }

    function parse(t) {
        let memTotal = 0, memAvail = 0
        for (const line of t.split("\n")) {
            const f = line.trim().split(/\s+/)
            if (/^\d+%$/.test(f[0])) panel.volume = parseInt(f[0])
            else if (f[0] === "Mute:") panel.muted = f[1] === "yes"
            else if (f[0].startsWith("dnd=")) panel.dnd = f[0] !== "dnd=0"
            else if (f[0].startsWith("night=")) panel.nightLight = f[0] === "night=1"
            else if (f[0].startsWith("host=")) panel.host = f[0].slice(5)
            else if (f[0].startsWith("windows=")) panel.tiled = f[0] === "windows=tiled"
            else if (f[0] === "cpu") {
                const n = f.slice(1).map(Number), idle = n[3] + n[4], total = n.reduce((a, b) => a + b, 0)
                if (panel.lastCpu) panel.cpu = 1 - (idle - panel.lastCpu[0]) / Math.max(1, total - panel.lastCpu[1])
                panel.lastCpu = [idle, total]
            }
            else if (f[0] === "MemTotal:") memTotal = Number(f[1])
            else if (f[0] === "MemAvailable:") memAvail = Number(f[1])
            else if (f[0] === "disk") {
                panel.disk = Number(f[3]) / Math.max(1, Number(f[2]))
                panel.diskText = (Number(f[3]) / 1048576).toFixed(0) + " / " + (Number(f[2]) / 1048576).toFixed(0) + Theme.t(" G", " Go")
            }
            else if (/^\d+(\.\d+)?$/.test(f[0])) {
                const s = Number(f[0]), h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60)
                panel.uptime = Theme.t("up ", "allumé depuis ") + (h > 0 ? h + " h " : "") + m + " min"
            }
        }
        if (memTotal > 0) {
            panel.mem = 1 - memAvail / memTotal
            panel.memText = ((memTotal - memAvail) / 1048576).toFixed(1) + " / " + (memTotal / 1048576).toFixed(0) + Theme.t(" G", " Go")
        }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    // the first real player (playerctld, a relay, is not one)
    readonly property var player: Mpris.players.values.find(p => !((p.dbusName || "") + (p.identity || "")).includes("playerctl")) ?? null

    // --- the panel ------------------------------------------------------------------------------
    Rectangle {
        id: card
        anchors.fill: parent
        radius: 18
        color: Theme.bg
        border.width: 1
        border.color: Qt.rgba(0.84, 0.71, 0.42, 0.45)
        focus: true
        Keys.onEscapePressed: panel.closeRequested()
        opacity: 0; scale: 0.97; transformOrigin: Item.TopRight
        Component.onCompleted: { opacity = 1; scale = 1 }
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        ColumnLayout {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
            spacing: 14

            // time, date, who and how long
            RowLayout {
                Layout.fillWidth: true
                Column {
                    Text { text: Qt.formatTime(clock.date, "HH:mm"); font.family: Theme.font; font.pixelSize: 38; font.weight: Font.DemiBold; color: Theme.bright }
                    Text { text: clock.date.toLocaleDateString(Qt.locale(), "dddd d MMMM"); font.family: Theme.font; font.pixelSize: 13; color: Theme.gold }
                }
                Item { Layout.fillWidth: true }
                Column {
                    Layout.alignment: Qt.AlignTop
                    spacing: 4
                    Text { anchors.right: parent.right; text: Quickshell.env("USER") + "@" + panel.host; font.family: Theme.font; font.pixelSize: 12; color: Theme.text }
                    Text { anchors.right: parent.right; text: panel.uptime; font.family: Theme.font; font.pixelSize: 11; color: Theme.dim }
                }
            }

            // quick apps
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: [
                        { icon: 0xf120, label: Theme.t("Terminal", "Terminal"), cmd: "~/.local/bin/naka-run terminal" },
                        { icon: 0xf07b, label: Theme.t("Files", "Fichiers"), cmd: "~/.local/bin/naka-run files" },
                        { icon: 0xf269, label: Theme.t("Web", "Web"), cmd: "~/.local/bin/naka-run browser" },
                        { icon: 0xf044, label: Theme.t("Editor", "Éditeur"), cmd: "~/.local/bin/naka-run editor" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true; implicitHeight: 40; radius: 12
                        color: qa.containsMouse ? Theme.surface2 : Theme.surface
                        Row {
                            anchors.centerIn: parent; spacing: 7
                            Text { text: Theme.ic(modelData.icon); font.family: Theme.icons; font.pixelSize: 14; color: Theme.jade; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: modelData.label; font.family: Theme.font; font.pixelSize: 11; color: Theme.text; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea { id: qa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: panel.runAndClose(modelData.cmd) }
                    }
                }
            }

            // sound
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                Text {
                    text: Theme.ic(panel.muted ? 0xf026 : (panel.volume > 50 ? 0xf028 : 0xf027))
                    font.family: Theme.icons; font.pixelSize: 17; color: panel.muted ? Theme.mute : Theme.sky
                    Layout.preferredWidth: 22
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: { panel.muted = !panel.muted; panel.run("pactl set-sink-mute @DEFAULT_SINK@ toggle") } }
                }
                Rectangle {
                    id: track
                    Layout.fillWidth: true; implicitHeight: 8; radius: 4; color: Theme.surface2
                    Rectangle {
                        width: track.width * Math.min(1, panel.volume / 100); height: parent.height; radius: 4
                        gradient: Gradient { orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Theme.jade } GradientStop { position: 1; color: Theme.sky } }
                        opacity: panel.muted ? 0.35 : 1
                    }
                    Rectangle {
                        x: track.width * Math.min(1, panel.volume / 100) - width / 2; anchors.verticalCenter: parent.verticalCenter
                        width: 16; height: 16; radius: 8; color: Theme.bright; border.color: Theme.gold; border.width: 2
                    }
                    MouseArea {
                        anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor
                        function set(x) {
                            panel.volume = Math.round(Math.max(0, Math.min(1, x / track.width)) * 100)
                            panel.run("pactl set-sink-volume @DEFAULT_SINK@ " + panel.volume + "%")
                        }
                        onPressed: (e) => set(e.x - 8)
                        onPositionChanged: (e) => { if (pressed) set(e.x - 8) }
                        onWheel: (w) => { panel.volume = Math.max(0, Math.min(100, panel.volume + (w.angleDelta.y > 0 ? 5 : -5)))
                                          panel.run("pactl set-sink-volume @DEFAULT_SINK@ " + panel.volume + "%") }
                    }
                }
                Text { text: panel.volume + "%"; font.family: Theme.font; font.pixelSize: 12; color: Theme.text; Layout.preferredWidth: 34; horizontalAlignment: Text.AlignRight }
            }

            // toggles and actions
            GridLayout {
                Layout.fillWidth: true
                columns: 3; rowSpacing: 8; columnSpacing: 8
                Tile { Layout.fillWidth: true; icon: panel.dnd ? 0xf1f6 : 0xf0f3; label: Theme.t("Do not disturb", "Ne pas déranger"); on: panel.dnd
                       onClicked: { panel.dnd = !panel.dnd; panel.run("~/.local/bin/naka-notify dnd") } }
                Tile { Layout.fillWidth: true; icon: 0xf186; label: Theme.t("Night light", "Éclairage nocturne"); on: panel.nightLight
                       onClicked: { panel.nightLight = !panel.nightLight
                                    panel.run("~/.local/bin/naka-settings set night_light " + (panel.nightLight ? 1 : 0)) } }
                Tile { Layout.fillWidth: true; icon: 0xf0570; label: Theme.t("Tiled windows", "Mosaïque"); on: panel.tiled
                       onClicked: { panel.tiled = !panel.tiled; panel.run("~/.local/bin/naka-windows mode toggle") } }
                Tile { Layout.fillWidth: true; icon: 0xf030; label: Theme.t("Screenshot", "Capture d'écran"); onClicked: panel.runAndClose("hyprshot -m region -o ~/Pictures/Screenshots") }
                Tile { Layout.fillWidth: true; icon: 0xf0ea; label: Theme.t("Clipboard", "Presse-papiers"); onClicked: panel.runAndClose("~/.local/bin/naka-menu clipboard") }
                Tile { Layout.fillWidth: true; icon: 0xf1fb; label: Theme.t("Pick a color", "Pipette")
                       onClicked: panel.runAndClose("c=$(hyprpicker -a) && notify-send -a Nakaniwa '" + Theme.t("Color copied", "Couleur copiée") + "' \"$c\"") }
                Tile { Layout.fillWidth: true; icon: 0xf065; label: Theme.t("Full screen", "Plein écran"); onClicked: panel.runAndClose("~/.local/bin/naka-bridge notify fullscreen") }
                Tile { Layout.fillWidth: true; icon: 0xf0379; label: Theme.t("Show desktop", "Afficher le bureau"); onClicked: panel.runAndClose("~/.local/bin/naka-windows desktop") }
                Tile { Layout.fillWidth: true; icon: 0xf1fc; label: Theme.t("Change the look", "Changer de look"); onClicked: panel.runAndClose("~/.local/bin/naka-menu rices") }
            }

            // what is playing (only when a player is there)
            Rectangle {
                visible: panel.player !== null
                Layout.fillWidth: true; implicitHeight: 62; radius: 14; color: Theme.surface
                RowLayout {
                    anchors.fill: parent; anchors.margins: 12; spacing: 10
                    Column {
                        Layout.fillWidth: true
                        Text { width: parent.width; elide: Text.ElideRight; text: panel.player ? (panel.player.trackTitle || panel.player.identity) : ""
                               font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.bright }
                        Text { width: parent.width; elide: Text.ElideRight; text: panel.player ? (panel.player.trackArtist || panel.player.identity) : ""
                               font.family: Theme.font; font.pixelSize: 11; color: Theme.dim }
                    }
                    Repeater {
                        model: [ { icon: 0xf048, act: "previous" }, { icon: -1, act: "toggle" }, { icon: 0xf051, act: "next" } ]
                        delegate: Text {
                            required property var modelData
                            text: Theme.ic(modelData.icon >= 0 ? modelData.icon : (panel.player && panel.player.isPlaying ? 0xf04c : 0xf04b))
                            font.family: Theme.icons; font.pixelSize: modelData.icon < 0 ? 18 : 13; color: modelData.icon < 0 ? Theme.gold : Theme.text
                            MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor
                                onClicked: { if (!panel.player) return
                                             if (modelData.act === "previous") panel.player.previous()
                                             else if (modelData.act === "next") panel.player.next()
                                             else panel.player.togglePlaying() } }
                        }
                    }
                }
            }

            // the system
            RowLayout {
                Layout.fillWidth: true
                spacing: 14
                Meter { Layout.fillWidth: true; label: "CPU"; value: panel.cpu; detail: Math.round(panel.cpu * 100) + " %"; tint: Theme.jade }
                Meter { Layout.fillWidth: true; label: Theme.t("Memory", "Mémoire"); value: panel.mem; detail: panel.memText; tint: Theme.sky }
                Meter { Layout.fillWidth: true; label: Theme.t("Disk", "Disque"); value: panel.disk; detail: panel.diskText; tint: Theme.gold }
            }

            // footer: the Nakaniwa menu, power
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: [
                        { icon: 0xf013, label: Theme.t("Settings", "Paramètres"), cmd: "~/.local/bin/naka-settings", tint: "gold" },
                        { icon: 0, label: Theme.t("Nakaniwa menu", "Menu Nakaniwa"), cmd: "~/.local/bin/naka-menu", tint: "gold" },
                        { icon: 0xf011, label: Theme.t("Power", "Alimentation"), cmd: "~/.local/bin/naka-menu power", tint: "red" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true; implicitWidth: what.implicitWidth + 20; implicitHeight: 36; radius: 12
                        color: fa.containsMouse ? Theme.surface2 : "transparent"
                        border.width: 1; border.color: Qt.rgba(0.23, 0.27, 0.47, 0.6)
                        Row {
                            id: what
                            anchors.centerIn: parent; spacing: 8
                            Image { visible: modelData.icon === 0; source: "file://" + panel.home + "/.local/share/nakaniwa/box/desktop/icons/naka-mark.svg"
                                    width: 15; height: 15; sourceSize: Qt.size(45, 45); anchors.verticalCenter: parent.verticalCenter }
                            Text { visible: modelData.icon !== 0; text: Theme.ic(modelData.icon); font.family: Theme.icons; font.pixelSize: 13
                                   color: modelData.tint === "red" ? Theme.red : Theme.gold; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: modelData.label; font.family: Theme.font; font.pixelSize: 11; color: Theme.text; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea { id: fa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: panel.runAndClose(modelData.cmd) }
                    }
                }
            }
        }
    }
}

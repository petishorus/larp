// The search of Activities, as on GNOME: what you type finds apps (a row of icons), a sum
// (the calculator), pages of Settings and files in your home (fd, at most 8, hidden folders left
// out), in that order. Return opens the chosen one (the first at start), the arrows move.
// Files are looked for 150 ms after the last key, once per search.
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: res
    property string query: ""
    signal done()

    readonly property string home: Quickshell.env("HOME")
    readonly property string q: query.trim().toLowerCase()

    // --- apps, as the apps grid finds them ----------------------------------------------------
    readonly property var allApps: DesktopEntries.applications.values.filter(e => !e.noDisplay)
    readonly property var apps: {
        if (!q) return []
        const hit = (e) => [e.name, e.genericName, e.comment, (e.keywords || []).join(" "), e.id]
                            .some(s => (s || "").toLowerCase().includes(q))
        const starts = allApps.filter(e => e.name.toLowerCase().startsWith(q)).sort((a, b) => a.name.localeCompare(b.name))
        const rest = allApps.filter(e => !e.name.toLowerCase().startsWith(q) && hit(e)).sort((a, b) => a.name.localeCompare(b.name))
        return starts.concat(rest).slice(0, Math.max(1, Math.floor((width - 40) / 112)))
    }

    // --- a sum: digits and + - * / ( ) . , % ^ only -------------------------------------------
    readonly property string sum: {
        if (!/^[\d\s+\-*/().,%^]+$/.test(query) || !/\d\s*[+\-*/%^]\s*[\d(]/.test(query)) return ""
        try {
            const v = Function('"use strict"; return (' + query.replace(/,/g, ".").replace(/\^/g, "**") + ")")()
            return typeof v === "number" && isFinite(v) ? String(Math.round(v * 1e10) / 1e10) : ""
        } catch (e) { return "" }
    }

    // --- pages of Settings (larp-settings PAGE), with the words people look for ----------------
    readonly property var pages: [
        { id: "network", label: "Network", icon: 0xf0ac, words: "network wifi wi-fi ethernet internet vpn proxy ip" },
        { id: "displays", label: "Displays", icon: 0xf108, words: "displays screen monitor resolution scale refresh night light" },
        { id: "sound", label: "Sound", icon: 0xf028, words: "sound volume audio speaker microphone mic output input" },
        { id: "notifications", label: "Notifications", icon: 0xf0f3, words: "notifications do not disturb dnd" },
        { id: "appearance", label: "Appearance", icon: 0xf1fc, words: "appearance background wallpaper theme look rice style dark" },
        { id: "desktop", label: "Desktop & Dock", icon: 0xf009, words: "desktop dock windows tiling tiled animations workspaces" },
        { id: "apps", label: "Default Apps", icon: 0xf00a, words: "default apps applications terminal browser" },
        { id: "keyboard", label: "Keyboard", icon: 0xf11c, words: "keyboard layout input shortcuts keys" },
        { id: "mouse", label: "Mouse & Touchpad", icon: 0xf245, words: "mouse touchpad pointer scroll speed natural" },
        { id: "power", label: "Power", icon: 0xf011, words: "power battery shut down restart log out lock" },
        { id: "datetime", label: "Date & Time", icon: 0xf017, words: "date time clock timezone time zone" },
        { id: "about", label: "System", icon: 0xf05a, words: "system about info version disk memory cpu gpu" }
    ]
    readonly property var settings: q.length < 2 ? [] : pages.filter(p => p.label.toLowerCase().includes(q) || p.words.split(" ").some(w => w.startsWith(q)))

    // --- files -----------------------------------------------------------------------------------
    property var files: []
    property string filesFor: ""
    onQueryChanged: { files = []; filesFor = ""; finder.running = false; if (q.length >= 2) wait.restart(); current = 0 }
    Timer { id: wait; interval: 150; onTriggered: { res.filesFor = res.q; finder.running = true } }
    Process {
        id: finder
        command: ["fd", "-i", "--max-results", "8", "--", res.filesFor, res.home]
        stdout: StdioCollector {
            onStreamFinished: if (res.filesFor === res.q) res.files = this.text.split("\n").filter(s => s)
        }
    }

    // --- one list for the keyboard: apps, the sum, settings, files ---------------------------------
    readonly property var flat: apps.map(a => ({ kind: "app", v: a }))
        .concat(sum ? [{ kind: "sum", v: sum }] : [])
        .concat(settings.map(p => ({ kind: "setting", v: p })))
        .concat(files.map(f => ({ kind: "file", v: f })))
    property int current: 0
    function move(d) { current = Math.max(0, Math.min(flat.length - 1, current + d)) }
    function isCurrent(kind, v) { const c = flat[current]; return !!c && c.kind === kind && c.v === v }
    function activate(item) {
        if (!item) return
        if (item.kind === "app") Pins.run(item.v)
        else if (item.kind === "sum") Quickshell.execDetached(["wl-copy", item.v])
        else if (item.kind === "setting") Quickshell.execDetached([home + "/.local/bin/larp-settings", item.v.id])
        else Quickshell.execDetached(["xdg-open", item.v])
        res.done()
    }
    function activateCurrent() { activate(flat[current]) }

    function shortPath(p) { return p.startsWith(home + "/") ? "~" + p.slice(home.length) : p }

    Flickable {
        anchors.fill: parent
        contentHeight: col.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: col
            width: Math.min(parent.width, 820)
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 18

            Text {
                visible: res.flat.length === 0 && !wait.running && !finder.running
                Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 40
                text: "No results"; font.family: Theme.font; font.pixelSize: 15; color: Theme.dim
            }

            // apps: one row of icons
            Row {
                visible: res.apps.length > 0
                Layout.alignment: Qt.AlignHCenter
                spacing: 0
                Repeater {
                    model: res.apps
                    delegate: Item {
                        id: app
                        required property var modelData
                        readonly property bool cur: res.isCurrent("app", modelData)
                        width: 112; height: 118
                        Rectangle {
                            anchors { fill: parent; margins: 5 }
                            radius: 16
                            color: appA.containsMouse || app.cur ? Theme.surface2 : "transparent"
                            border.width: app.cur ? 1 : 0; border.color: Qt.rgba(0.84, 0.71, 0.42, 0.6)
                        }
                        Image {
                            id: appIc
                            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 16 }
                            width: 52; height: 52; sourceSize.width: 104; sourceSize.height: 104
                            source: Quickshell.iconPath(app.modelData.icon, "application-x-executable")
                            asynchronous: true
                        }
                        Text {
                            anchors { top: appIc.bottom; topMargin: 8; left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8 }
                            horizontalAlignment: Text.AlignHCenter
                            text: app.modelData.name; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.Wrap
                            font.family: Theme.font; font.pixelSize: 12; color: Theme.text
                        }
                        MouseArea { id: appA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: res.activate({ kind: "app", v: app.modelData }) }
                    }
                }
            }

            // the sum
            Group {
                visible: res.sum !== ""
                title: "Calculator"; icon: Quickshell.iconPath("org.gnome.Calculator", "accessories-calculator")
                Line {
                    label: res.query.trim() + " = " + res.sum; sub: "Return: copy the result"
                    glyph: 0xf1ec; cur: res.isCurrent("sum", res.sum)
                    onClicked: res.activate({ kind: "sum", v: res.sum })
                }
            }

            // settings
            Group {
                visible: res.settings.length > 0
                title: "Settings"; icon: Quickshell.iconPath("preferences-system", "applications-system")
                Repeater {
                    model: res.settings
                    delegate: Line {
                        required property var modelData
                        label: modelData.label; sub: "Settings"; glyph: modelData.icon
                        cur: res.isCurrent("setting", modelData)
                        onClicked: res.activate({ kind: "setting", v: modelData })
                    }
                }
            }

            // files
            Group {
                visible: res.files.length > 0
                title: "Files"; icon: Quickshell.iconPath("system-file-manager", "folder")
                Repeater {
                    model: res.files
                    delegate: Line {
                        required property string modelData
                        readonly property bool dir: modelData.endsWith("/")
                        readonly property string path: dir ? modelData.slice(0, -1) : modelData
                        label: path.slice(path.lastIndexOf("/") + 1)
                        sub: res.shortPath(path.slice(0, path.lastIndexOf("/")) || "/")
                        image: Quickshell.iconPath(dir ? "folder" : "text-x-generic", "unknown")
                        cur: res.isCurrent("file", modelData)
                        onClicked: res.activate({ kind: "file", v: modelData })
                    }
                }
            }
        }
    }

    // a section: its provider on the left, its results on the right (GNOME's layout)
    component Group: RowLayout {
        property string title: ""
        property string icon: ""
        default property alias content: lines.data
        Layout.fillWidth: true
        spacing: 16
        ColumnLayout {
            Layout.preferredWidth: 120
            Layout.alignment: Qt.AlignTop
            spacing: 4
            Image { Layout.alignment: Qt.AlignHCenter; width: 40; height: 40; sourceSize.width: 80; sourceSize.height: 80
                    Layout.preferredWidth: 40; Layout.preferredHeight: 40; source: parent.parent.icon }
            Text { Layout.alignment: Qt.AlignHCenter; text: parent.parent.title
                   font.family: Theme.font; font.pixelSize: 12; color: Theme.dim }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: lines.implicitHeight + 8
            radius: 14
            color: Theme.surface
            border.width: 1; border.color: Theme.line
            ColumnLayout { id: lines; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 4 } spacing: 0 }
        }
    }

    // a result: a glyph or an icon, a name, where it is
    component Line: Rectangle {
        property string label: ""
        property string sub: ""
        property int glyph: 0
        property string image: ""
        property bool cur: false
        signal clicked()
        Layout.fillWidth: true
        implicitHeight: 48
        radius: 10
        color: lineA.containsMouse || cur ? Theme.surface2 : "transparent"
        border.width: cur ? 1 : 0; border.color: Qt.rgba(0.84, 0.71, 0.42, 0.6)
        Text { visible: parent.image === ""; anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
               width: 24; horizontalAlignment: Text.AlignHCenter
               text: Theme.ic(parent.glyph); font.family: Theme.icons; font.pixelSize: 17; color: Theme.jade }
        Image { visible: parent.image !== ""; anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                width: 28; height: 28; sourceSize.width: 56; sourceSize.height: 56; source: parent.image }
        Column {
            anchors { left: parent.left; leftMargin: 52; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            Text { width: parent.width; text: parent.parent.label; elide: Text.ElideMiddle; textFormat: Text.PlainText
                   font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Medium; color: Theme.bright }
            Text { width: parent.width; text: parent.parent.sub; elide: Text.ElideMiddle; textFormat: Text.PlainText
                   font.family: Theme.font; font.pixelSize: 11; color: Theme.dim }
        }
        MouseArea { id: lineA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }
}

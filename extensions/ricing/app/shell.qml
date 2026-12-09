//@ pragma AppId larp-make-rice
// Make a rice — the app of the Ricing extension, in Jade & Tide (the look of the Settings app).
// Opened by `rice make` (the dock, the apps grid, the LARP menu); a process of its own that exists
// only while the window is open. It reads the state with `app.sh get` and acts with
// `app.sh <action> …`; what the actions print goes to an activity log shown at the bottom.
//   qs ipc -p <this folder> call makerice open [rice]
// Pages: a rice (preview, apply, live preview, work on it with an AI, undo and versions, files and
// sharing), a new rice (name, starting point, idea, AI), help (the ways to work with an AI).
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts

ShellRoot {
    id: root
    readonly property string app: Quickshell.env("HOME") + "/.local/share/wsl-desktop/extensions/ricing/app/app.sh"
    readonly property string logPath: Quickshell.env("HOME") + "/.cache/wsl-desktop/make-a-rice.log"
    readonly property string iconPath: Qt.resolvedUrl("larp-make-rice.svg")

    property var st: ({ rices: [], current: "base", ai: "claude" })
    property string page: "rice"            // rice | new | help
    property string sel: Quickshell.env("LARP_MAKE_RICE") || ""
    property string desk: "unknown"         // Claude Desktop: connected | not-connected | absent | unknown
    property string busy: ""                // what is running (buttons wait)
    property string ai: "claude"
    property bool loaded: false

    readonly property var yours: st.rices.filter(r => r.kind === "yours")
    readonly property var builtIn: st.rices.filter(r => r.kind !== "yours")
    readonly property var cur: st.rices.find(r => r.id === sel) || null

    IpcHandler {
        target: "makerice"
        function open(rice: string): void {
            if (rice !== "") { root.sel = rice; root.page = "rice" }
            probe.running = true
        }
    }

    // --- state ----------------------------------------------------------------------------------
    Process {
        id: probe
        running: true
        command: [root.app, "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.st = JSON.parse(this.text) } catch (e) { return }
                if (!root.loaded) {
                    root.loaded = true
                    root.ai = root.st.ai || "claude"
                    if (root.sel === "" || !root.cur)
                        root.sel = root.yours.length ? (root.yours.find(r => r.active) || root.yours[0]).id : ""
                    if (root.sel === "") root.page = "new"
                }
            }
        }
    }
    Process {
        id: deskProbe
        running: true
        command: [root.app, "desk"]
        stdout: StdioCollector { onStreamFinished: root.desk = this.text.trim() || "unknown" }
    }
    Timer { id: later; interval: 700; onTriggered: probe.running = true }
    Timer { interval: 4000; running: win.visible; repeat: true; onTriggered: if (!probe.running) probe.running = true }

    // one action at a time; then(stdout) runs when it is done, and the state is read again
    property var then: null
    Process {
        id: job
        stdout: StdioCollector {
            onStreamFinished: {
                const f = root.then; root.then = null; root.busy = ""
                probe.running = true
                if (f) f(this.text.trim())
            }
        }
    }
    function act(label, args, then) {
        if (busy !== "") return
        busy = label; root.then = then || null
        job.command = [root.app].concat(args)
        job.running = true
    }
    function quick(args) { Quickshell.execDetached([root.app].concat(args)); later.restart() }

    // --- activity log ---------------------------------------------------------------------------
    property string logText: ""
    FileView {
        id: logFile
        path: root.logPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const l = text().split("\n")
            root.logText = l.slice(Math.max(0, l.length - 120)).join("\n").trim()
        }
    }

    // the ways to work with an AI
    readonly property var ais: [
        { id: "claude", name: "claude.ai", sub: "In your browser · a free account works", badge: "Free", icon: 0xf0ac },
        { id: "chatgpt", name: "ChatGPT", sub: "In your browser · free or paid", icon: 0xf0ac },
        { id: "gemini", name: "Gemini", sub: "In your browser · free or paid", icon: 0xf0ac },
        { id: "lechat", name: "Le Chat", sub: "Mistral, in your browser", icon: 0xf0ac },
        { id: "desktop", name: "Claude Desktop", sub: "", icon: 0xf108 },
        { id: "agent", name: "An agent or an editor", sub: "Claude Code, VS Code + Copilot, Cursor, Codex…", icon: 0xf121 },
        { id: "otherchat", name: "Another chat", sub: "DeepSeek, Copilot… you open it yourself", icon: 0xf086 },
        { id: "copy", name: "By hand", sub: "Copy a message for any chat, paste the answers back", icon: 0xf0c5 }
    ]
    function deskSub() {
        if (desk === "connected") return "Connected: the AI edits and checks your rice itself"
        if (desk === "not-connected") return "Found · Start connects it first (once)"
        if (desk === "absent") return "Not found on this PC (claude.ai/download)"
        return "Pro or Max, or try it with a free account"
    }
    function aiNote(id) {
        switch (id) {
        case "claude": case "chatgpt": case "gemini": case "lechat": case "otherchat":
            return "Opens " + (id === "otherchat" ? "nothing in the browser: open your chat yourself" : "the chat on Windows") +
                   " and the rice chat window. Its YOUR TURN box says the one thing to do: paste the first message (Ctrl+V) in a new chat, then copy each whole answer: LARP writes the files and shows them at once."
        case "desktop":
            return desk === "connected" ? "Puts your first message in the clipboard and turns the live preview on: in Claude Desktop, a new chat, Ctrl+V, send."
                                        : "Opens a terminal that connects Claude Desktop to LARP (once). Then quit Claude Desktop completely, open it again and press Start again."
        case "agent":
            return "Opens the rice folder (VS Code if you have it) and a terminal there, and turns the live preview on. Tell your agent: Read AGENTS.md and RECIPES.md, then your idea."
        case "copy":
            return "Copies your rules and files for any chat. Paste them, send, then copy the answer and run rice take in a terminal (rice chat does all of this for you)."
        }
        return ""
    }

    // --- building blocks (the Settings app's, in Jade & Tide) ---------------------------------------
    component Label: Text { font.family: Theme.font; font.pixelSize: 14; color: Theme.text; wrapMode: Text.WordWrap }
    component Icon: Text { property int code: 0; text: Theme.ic(code); font.family: Theme.icons; font.pixelSize: 16; color: Theme.jade }

    component Group: ColumnLayout {
        property string title: ""
        property string note: ""
        default property alias rows: box.data
        Layout.fillWidth: true
        spacing: 8
        Label { visible: parent.title !== ""; text: parent.title; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.gold; leftPadding: 4 }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: box.implicitHeight
            radius: 14; color: Theme.surface
            border.width: 1; border.color: Qt.rgba(0.23, 0.27, 0.47, 0.6)
            ColumnLayout { id: box; width: parent.width; spacing: 0 }
        }
        Label { visible: parent.note !== ""; text: parent.note; Layout.fillWidth: true; font.pixelSize: 12; color: Theme.dim; leftPadding: 4 }
    }

    component SRow: Item {
        id: row
        property string title: ""
        property string sub: ""
        property int icon: 0
        property bool first: false
        property bool clickable: false
        default property alias trailing: tail.data
        signal clicked()
        Layout.fillWidth: true
        implicitHeight: Math.max(58, texts.implicitHeight + 24, tail.implicitHeight + 24)
        Rectangle { visible: !row.first; anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 16; rightMargin: 16 }
                    height: 1; color: Qt.rgba(0.23, 0.27, 0.47, 0.45) }
        Rectangle { anchors.fill: parent; anchors.margins: 3; radius: 11; visible: row.clickable && hover.containsMouse; color: Theme.surface2 }
        MouseArea { id: hover; anchors.fill: parent; hoverEnabled: row.clickable; enabled: row.clickable
                    cursorShape: row.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: row.clicked() }
        RowLayout {
            anchors { fill: parent; leftMargin: 18; rightMargin: 16 }
            spacing: 14
            Icon { visible: row.icon !== 0; code: row.icon; Layout.preferredWidth: 20; horizontalAlignment: Text.AlignHCenter }
            ColumnLayout {
                id: texts
                Layout.fillWidth: true
                spacing: 2
                Label { Layout.fillWidth: true; text: row.title; color: Theme.bright }
                Label { Layout.fillWidth: true; visible: row.sub !== ""; text: row.sub; font.pixelSize: 12; color: Theme.dim }
            }
            RowLayout { id: tail; spacing: 8 }
        }
    }

    component Toggle: Rectangle {
        id: tg
        property bool on: false
        signal toggled()
        implicitWidth: 48; implicitHeight: 26; radius: 13
        color: on ? Theme.jade : Theme.surface2
        border.width: 1; border.color: on ? Theme.jade : Theme.line
        Behavior on color { ColorAnimation { duration: 120 } }
        Rectangle { width: 20; height: 20; radius: 10; y: 3; x: tg.on ? tg.width - width - 3 : 3
                    color: tg.on ? Theme.navy : Theme.text
                    Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tg.toggled() }
    }

    component Button: Rectangle {
        id: bt
        property string text: ""
        property int icon: 0
        property bool accent: false
        property bool danger: false
        property bool enabled_: root.busy === ""
        signal clicked()
        implicitWidth: btRow.implicitWidth + 28; implicitHeight: 34; radius: 10
        opacity: enabled_ ? 1 : 0.45
        color: accent ? (ba.containsMouse ? Theme.sand : Theme.gold)
                      : danger ? (ba.containsMouse ? Qt.rgba(0.91, 0.47, 0.54, 0.35) : Qt.rgba(0.91, 0.47, 0.54, 0.16))
                      : (ba.containsMouse ? Theme.line : Theme.surface2)
        border.width: danger ? 1 : 0; border.color: Qt.rgba(0.91, 0.47, 0.54, 0.6)
        Row {
            id: btRow; anchors.centerIn: parent; spacing: 8
            Icon { visible: bt.icon !== 0; code: bt.icon; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter
                   color: bt.accent ? Theme.navy : bt.danger ? Theme.red : Theme.jade }
            Label { text: bt.text; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter
                    color: bt.accent ? Theme.navy : bt.danger ? Theme.red : Theme.text; font.weight: bt.accent ? Font.DemiBold : Font.Normal }
        }
        MouseArea { id: ba; anchors.fill: parent; hoverEnabled: true; enabled: bt.enabled_
                    cursorShape: Qt.PointingHandCursor; onClicked: bt.clicked() }
    }

    component Field: Rectangle {
        id: fd
        property alias text: input.text
        property string hint: ""
        property bool multiline: false
        signal accepted()
        Layout.fillWidth: true
        implicitHeight: multiline ? Math.max(84, area.implicitHeight + 22) : 40
        radius: 10; color: Theme.navy
        border.width: 1; border.color: (input.activeFocus || area.activeFocus) ? Qt.rgba(0.84, 0.71, 0.42, 0.75) : Theme.line
        TextInput {
            id: input
            visible: !fd.multiline
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 14 }
            font.family: Theme.font; font.pixelSize: 14; color: Theme.bright; selectionColor: Theme.jade; clip: true
            onAccepted: fd.accepted()
        }
        TextEdit {
            id: area
            visible: fd.multiline
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            font.family: Theme.font; font.pixelSize: 14; color: Theme.bright; selectionColor: Theme.jade
            wrapMode: TextEdit.Wrap
            text: input.text
            onTextChanged: if (fd.multiline && input.text !== text) input.text = text
        }
        Text {
            anchors { left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
            y: fd.multiline ? 12 : (parent.height - height) / 2
            visible: input.text.length === 0
            text: fd.hint; wrapMode: Text.WordWrap
            font.family: Theme.font; font.pixelSize: 14; color: Theme.mute
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; acceptedButtons: Qt.NoButton }
        function focusIt() { if (multiline) area.forceActiveFocus(); else input.forceActiveFocus() }
        function clear() { input.text = ""; area.text = "" }
    }

    // a thumbnail of a rice: its preview, else its wallpaper, else its colors
    component Thumb: ClippingRectangle {
        id: th
        property var rice: null
        radius: 8
        color: Theme.navy
        Rectangle {
            anchors.fill: parent
            gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: 0; color: th.rice && th.rice.colors && th.rice.colors.length ? th.rice.colors[0] : Theme.surface2 }
                GradientStop { position: 1; color: th.rice && th.rice.colors && th.rice.colors.length > 1 ? th.rice.colors[1] : Theme.navy } }
        }
        Image {
            anchors.fill: parent
            readonly property string p: th.rice ? (th.rice.preview || th.rice.wallpaper || "") : ""
            source: p !== "" ? "file://" + p + (th.rice.mtime ? "?" + th.rice.mtime : "") : ""
            fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false
            sourceSize.width: th.width > 300 ? 1200 : 320
        }
    }

    // the AI picker: cards, one chosen
    component AiPicker: GridLayout {
        id: ap
        columns: width > 620 ? 2 : 1
        columnSpacing: 8; rowSpacing: 8
        Layout.fillWidth: true
        Repeater {
            model: root.ais
            delegate: Rectangle {
                required property var modelData
                readonly property bool on: root.ai === modelData.id
                Layout.fillWidth: true
                implicitHeight: 62; radius: 12
                color: on ? Qt.rgba(0.84, 0.71, 0.42, 0.16) : (ma.containsMouse ? Theme.surface2 : Theme.navy)
                border.width: 1; border.color: on ? Qt.rgba(0.84, 0.71, 0.42, 0.8) : Theme.line
                RowLayout {
                    anchors { fill: parent; leftMargin: 14; rightMargin: 12 }
                    spacing: 12
                    Icon { code: modelData.icon; color: parent.parent.on ? Theme.gold : Theme.jade; Layout.preferredWidth: 20; horizontalAlignment: Text.AlignHCenter }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 1
                        RowLayout {
                            spacing: 8
                            Label { text: modelData.name; color: Theme.bright; font.weight: Font.DemiBold; wrapMode: Text.NoWrap }
                            Rectangle { visible: !!modelData.badge; implicitWidth: bl.implicitWidth + 12; implicitHeight: 18; radius: 9; color: Qt.rgba(0.36, 0.73, 0.65, 0.22)
                                        Label { id: bl; anchors.centerIn: parent; text: modelData.badge || ""; font.pixelSize: 11; color: Theme.mint } }
                        }
                        Label { Layout.fillWidth: true; text: modelData.id === "desktop" ? root.deskSub() : modelData.sub
                                font.pixelSize: 12; color: Theme.dim; elide: Text.ElideRight; wrapMode: Text.NoWrap }
                    }
                }
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.ai = modelData.id }
            }
        }
    }

    // --- the window -----------------------------------------------------------------------------
    FloatingWindow {
        id: win
        title: "Make a rice"
        implicitWidth: 1140
        implicitHeight: 780
        color: "#0d1330"
        onClosed: Qt.quit()

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // side bar: the rices
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 280
                color: "#0f1638"
                ColumnLayout {
                    anchors { fill: parent; margins: 14 }
                    spacing: 4
                    RowLayout {
                        Layout.bottomMargin: 10; Layout.leftMargin: 4; spacing: 10
                        Image { source: root.iconPath; sourceSize.width: 34; sourceSize.height: 34; Layout.preferredWidth: 34; Layout.preferredHeight: 34 }
                        ColumnLayout {
                            spacing: 0
                            Label { text: "Make a rice"; font.pixelSize: 19; font.weight: Font.DemiBold; color: Theme.bright }
                            Label { text: "Your look for LARP, with an AI"; font.pixelSize: 11; color: Theme.dim }
                        }
                    }
                    Button { Layout.fillWidth: true; Layout.bottomMargin: 8; accent: true; icon: 0xf067; text: "New rice"; enabled_: true
                             onClicked: { root.page = "new"; newName.focusIt() } }

                    Flickable {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        contentHeight: list.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                        ColumnLayout {
                            id: list
                            width: parent.width
                            spacing: 3
                            Label { text: "YOUR RICES"; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1; color: Theme.mute; Layout.leftMargin: 8; Layout.topMargin: 4 }
                            Label { visible: root.yours.length === 0 && root.loaded; Layout.fillWidth: true; Layout.leftMargin: 8
                                    text: "None yet: press New rice."; font.pixelSize: 12; color: Theme.dim }
                            Repeater { model: root.yours; delegate: riceRow }
                            Label { text: "BUILT IN"; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1; color: Theme.mute; Layout.leftMargin: 8; Layout.topMargin: 12 }
                            Repeater { model: root.builtIn; delegate: riceRow }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: 40; radius: 12
                        readonly property bool sel: root.page === "help"
                        color: sel ? Qt.rgba(0.84, 0.71, 0.42, 0.18) : (hh.containsMouse ? Theme.surface : "transparent")
                        RowLayout { anchors { fill: parent; leftMargin: 14 } spacing: 12
                            Icon { code: 0xf059; color: parent.parent.sel ? Theme.gold : Theme.jade; font.pixelSize: 15 }
                            Label { text: "How it works"; color: Theme.text } }
                        MouseArea { id: hh; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.page = "help" }
                    }
                    Label { text: "LARP " + (root.st.larp || ""); font.pixelSize: 11; color: Theme.mute; Layout.leftMargin: 8 }
                }
            }
            Component {
                id: riceRow
                Rectangle {
                    required property var modelData
                    readonly property bool sel: root.page === "rice" && root.sel === modelData.id
                    Layout.fillWidth: true; implicitHeight: 54; radius: 12
                    color: sel ? Qt.rgba(0.84, 0.71, 0.42, 0.18) : (rr.containsMouse ? Theme.surface : "transparent")
                    border.width: sel ? 1 : 0; border.color: Qt.rgba(0.84, 0.71, 0.42, 0.55)
                    RowLayout {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 10 }
                        spacing: 10
                        Thumb { rice: modelData; Layout.preferredWidth: 58; Layout.preferredHeight: 36 }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 0
                            Label { Layout.fillWidth: true; text: modelData.name; color: Theme.bright; elide: Text.ElideRight; wrapMode: Text.NoWrap }
                            Label { Layout.fillWidth: true; font.pixelSize: 11; elide: Text.ElideRight; wrapMode: Text.NoWrap
                                    color: modelData.live ? Theme.mint : modelData.active ? Theme.gold : Theme.dim
                                    text: modelData.live ? "● Live preview" : modelData.active ? "● On your desktop" : (modelData.id !== modelData.name ? modelData.id : (modelData.description || "")) }
                        }
                    }
                    MouseArea { id: rr; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { root.sel = modelData.id; root.page = "rice"; root.confirmDelete = false } }
                }
            }
            Rectangle { Layout.fillHeight: true; implicitWidth: 1; color: "#1a2350" }

            // the page, and the activity log under it
            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                spacing: 0
                Flickable {
                    id: flick
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentHeight: content.implicitHeight + 56
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ColumnLayout {
                        id: content
                        x: Math.max(28, (flick.width - width) / 2); y: 26
                        width: Math.min(760, flick.width - 56)
                        spacing: 22

                        // ===== a rice =====
                        ColumnLayout {
                            visible: root.page === "rice" && root.cur !== null
                            Layout.fillWidth: true
                            spacing: 22
                            readonly property var r: root.cur || ({})
                            readonly property bool mine: r.kind === "yours"

                            // preview
                            Thumb {
                                rice: root.cur
                                Layout.fillWidth: true; Layout.preferredHeight: width * 9 / 16 > 380 ? 380 : width * 9 / 16
                                radius: 16
                                Rectangle { anchors.fill: parent; radius: 16; color: "transparent"; border.width: 1; border.color: Qt.rgba(0.23, 0.27, 0.47, 0.8) }
                                Rectangle {
                                    visible: root.cur && !root.cur.preview
                                    anchors { left: parent.left; bottom: parent.bottom; margins: 12 }
                                    implicitWidth: np.implicitWidth + 20; implicitHeight: 28; radius: 14; color: Qt.rgba(0.04, 0.07, 0.19, 0.8)
                                    Label { id: np; anchors.centerIn: parent; font.pixelSize: 12; color: Theme.text
                                            text: parent.parent.parent.mine ? "No preview yet: apply it, then Take a preview" : "Wallpaper of this rice" }
                                }
                                Row {
                                    anchors { right: parent.right; top: parent.top; margins: 12 }
                                    spacing: 6
                                    Rectangle { visible: root.cur && root.cur.active; implicitWidth: ab.implicitWidth + 20; implicitHeight: 26; radius: 13; color: Theme.gold
                                                Label { id: ab; anchors.centerIn: parent; text: "On your desktop"; font.pixelSize: 12; color: Theme.navy; font.weight: Font.DemiBold } }
                                    Rectangle { visible: root.cur && root.cur.live; implicitWidth: lb.implicitWidth + 20; implicitHeight: 26; radius: 13; color: Theme.jade
                                                Label { id: lb; anchors.centerIn: parent; text: "● Live"; font.pixelSize: 12; color: Theme.navy; font.weight: Font.DemiBold } }
                                }
                            }

                            // title and the main actions
                            RowLayout {
                                Layout.fillWidth: true; spacing: 14
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 3
                                    Label { Layout.fillWidth: true; text: parent.parent.parent.r.name || ""; font.pixelSize: 24; font.weight: Font.DemiBold; color: Theme.bright }
                                    Label { Layout.fillWidth: true; font.pixelSize: 13; color: Theme.dim
                                            readonly property var r: parent.parent.parent.r
                                            text: (r.kind === "yours" ? "Yours" : r.kind === "base" ? "The default look of LARP" : "Comes with LARP") +
                                                  (r.author ? " · by " + r.author : "") + (r.version ? " · " + r.version : "") + (r.source ? " · from " + r.source : "") }
                                    Label { Layout.fillWidth: true; visible: !!parent.parent.parent.r.description; text: parent.parent.parent.r.description || ""; color: Theme.text }
                                }
                            }
                            Flow {
                                Layout.fillWidth: true; spacing: 8
                                readonly property var r: parent.r
                                Button { accent: !parent.r.active; icon: parent.r.active ? 0xf00c : 0xf04b
                                         text: parent.r.active ? "On your desktop" : "Put it on my desktop"
                                         enabled_: root.busy === "" && !parent.r.active
                                         onClicked: root.act("Applying " + parent.r.id + "…", ["apply", parent.r.id]) }
                                Button { visible: parent.r.kind === "yours"; icon: parent.r.live ? 0xf04c : 0xf06e
                                         text: parent.r.live ? "Stop the live preview" : "Live preview"
                                         onClicked: root.quick(["live", parent.r.id, parent.r.live ? "off" : "on"]) }
                                Button { visible: parent.r.kind !== "yours"; icon: 0xf0c5; text: "Make my own copy"
                                         onClicked: { root.page = "new"; newFrom.current = parent.r.kind === "base" ? "base" : parent.r.id; newName.focusIt() } }
                                Button { visible: root.st.current !== "base" && parent.r.id !== "base"; icon: 0xf0e2; text: "Back to Jade & Tide"
                                         onClicked: root.act("Back to the default look…", ["reset"]) }
                            }

                            // with an AI
                            Group {
                                visible: parent.mine
                                title: "Work on it with an AI"
                                note: root.aiNote(root.ai)
                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.margins: 16; spacing: 12
                                    Field { id: idea; multiline: true
                                            hint: "What should change? e.g. warmer colors, a thin bar at the top, my picture as the wallpaper. Leave it empty to go on where you stopped." }
                                    AiPicker {}
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Label { Layout.fillWidth: true; font.pixelSize: 12; color: Theme.dim
                                                text: "A version is saved before each session: you can always go back." }
                                        Button { accent: true; icon: 0xf135; text: root.ai === "desktop" && root.desk !== "connected" ? "Connect Claude Desktop" : "Start"
                                                 onClicked: root.act("Starting…", ["start", root.cur.id, root.ai, idea.text], () => { idea.clear(); deskProbe.running = true }) }
                                    }
                                }
                            }

                            // undo and versions
                            Group {
                                visible: parent.mine
                                title: "Undo and versions"
                                note: "Versions are copies of the rice's files, kept outside it (the 30 newest). Restoring one saves the current state first."
                                SRow { first: true; icon: 0xf0e2; title: "Undo the AI's last change"; sub: "The files the last answer wrote (rice chat, rice take)"
                                       Button { text: "Undo"; onClicked: root.act("Undoing…", ["undo", root.cur.id]) } }
                                SRow { icon: 0xf0c7; title: "Save a version now"
                                       Field { id: verName; Layout.preferredWidth: 220; hint: "Name, e.g. nice bar"; onAccepted: saveBt.clicked() }
                                       Button { id: saveBt; text: "Save"; onClicked: root.act("Saving…", ["save", root.cur.id, verName.text || "Saved"], () => verName.clear()) } }
                                Repeater {
                                    model: root.cur && root.cur.versions ? root.cur.versions.slice(0, 8) : []
                                    delegate: SRow {
                                        required property var modelData
                                        icon: 0xf1da; title: modelData.label; sub: modelData.when
                                        Button { text: "Restore"; onClicked: root.act("Restoring…", ["restore", root.cur.id, modelData.file]) }
                                        Text { text: Theme.ic(0xf00d); font.family: Theme.icons; font.pixelSize: 13; color: fx.containsMouse ? Theme.red : Theme.mute
                                               MouseArea { id: fx; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                           onClicked: root.quick(["forget", root.cur.id, modelData.file]) } }
                                    }
                                }
                            }

                            // name, files, sharing
                            Group {
                                visible: parent.mine
                                title: "Name, files and sharing"
                                SRow { first: true; icon: 0xf044; title: "Name and description"
                                       sub: "Shown in this list, in the Settings app and to people you share it with"
                                       clickable: true; onClicked: metaBox.visible = !metaBox.visible }
                                ColumnLayout {
                                    id: metaBox; visible: false
                                    Layout.fillWidth: true; Layout.leftMargin: 52; Layout.rightMargin: 16; Layout.bottomMargin: 14; spacing: 8
                                    Field { id: metaName; hint: "Name, e.g. Autumn night" }
                                    Field { id: metaDesc; hint: "One line, e.g. Warm browns and orange, a thin bar at the top" }
                                    Button { text: "Save"; onClicked: root.act("Saving…", ["rename-meta", root.cur.id, metaName.text, metaDesc.text],
                                                                              () => { metaName.clear(); metaDesc.clear(); metaBox.visible = false }) }
                                }
                                SRow { icon: 0xf030; title: "Take a preview"; sub: "Put this rice on your desktop and arrange it: the window hides, then a screenshot in 3 seconds"
                                       Button { text: "Take"; enabled_: root.busy === "" && root.cur && root.cur.active
                                                onClicked: { win.visible = false; root.act("Screenshot…", ["shot", root.cur.id], () => { win.visible = true }) } } }
                                SRow { icon: 0xf00c; title: "Check it"; sub: "Before sharing: format, files, credits"
                                       Button { text: "Check"; onClicked: root.act("Checking…", ["check", root.cur.id]) } }
                                SRow { icon: 0xf07c; title: "Open its folder"; sub: root.cur ? (root.cur.from || root.cur.dir) : ""
                                       Button { text: "Files"; onClicked: root.quick(["folder", root.cur.from || root.cur.dir]) }
                                       Button { visible: !!root.st.code; text: "VS Code"; onClicked: root.quick(["code", root.cur.id]) } }
                                SRow { icon: 0xf1e0; title: "Export it to Windows"; sub: "A copy in Documents\\LARP rices, to put on GitHub or send to a friend"
                                       Button { text: "Export"; onClicked: root.act("Exporting…", ["export", root.cur.id]) } }
                                SRow { icon: 0xf24d; title: "Duplicate"
                                       Field { id: dupName; Layout.preferredWidth: 220; hint: "Name of the copy" }
                                       Button { text: "Copy"; onClicked: root.act("Copying…", ["duplicate", root.cur.id, dupName.text],
                                                                                 (id) => { dupName.clear(); if (id) { root.sel = id.split("\n").pop() } }) } }
                                SRow { icon: 0xf1f8; title: root.confirmDelete ? "Delete it for good?" : "Delete"
                                       sub: root.confirmDelete ? "Its files go; a last version is kept, found again if you make a rice with the same name" : "Asks again first"
                                       Button { visible: root.confirmDelete; text: "Keep it"; onClicked: root.confirmDelete = false }
                                       Button { danger: true; text: root.confirmDelete ? "Delete" : "Delete…"
                                                onClicked: { if (!root.confirmDelete) { root.confirmDelete = true; return }
                                                             root.confirmDelete = false
                                                             const gone = root.cur.id
                                                             root.act("Deleting…", ["delete", gone], () => {
                                                                 const next = root.yours.find(r => r.id !== gone)
                                                                 root.sel = next ? next.id : ""; root.page = next ? "rice" : "new" }) } } }
                            }
                        }

                        // ===== a new rice =====
                        ColumnLayout {
                            visible: root.page === "new" || (root.page === "rice" && root.cur === null)
                            Layout.fillWidth: true
                            spacing: 22
                            ColumnLayout {
                                spacing: 4
                                Label { text: "Make a new rice"; font.pixelSize: 24; font.weight: Font.DemiBold; color: Theme.bright }
                                Label { Layout.fillWidth: true; color: Theme.dim
                                        text: "A rice is a look for LARP: colors, bar, dock, wallpaper, windows. Give it a name, pick where it starts from, and your AI does the rest. Your desktop changes only when you say so, and Jade & Tide is always one click away." }
                            }
                            Group {
                                title: "1. Its name"
                                note: root.newId() === "" ? "Letters, digits and spaces." :
                                      root.st.rices.some(r => r.id === root.newId()) ? "You already have a rice called " + root.newId() + "." : "Its folder: " + root.newId()
                                Field { id: newName; Layout.margins: 12; hint: "e.g. Autumn night" }
                            }
                            Group {
                                title: "2. Start from"
                                GridLayout {
                                    id: newFrom
                                    property string current: "base"
                                    Layout.fillWidth: true; Layout.margins: 12
                                    columns: width > 560 ? 3 : 1; columnSpacing: 8; rowSpacing: 8
                                    Repeater {
                                        model: [{ id: "base", name: "Jade & Tide", sub: "A copy of the default look: dock, top bar, control center. The easiest start." },
                                                { id: "template", name: "A blank template", sub: "A bar (waybar) and a blue night look: more to build yourself." }]
                                               .concat(root.st.rices.filter(r => r.kind !== "base").map(r => ({ id: r.id, name: r.name, sub: "A copy of this rice", rice: r })))
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool on: newFrom.current === modelData.id
                                            Layout.fillWidth: true; implicitHeight: 84; radius: 12
                                            color: on ? Qt.rgba(0.84, 0.71, 0.42, 0.16) : (fm.containsMouse ? Theme.surface2 : Theme.navy)
                                            border.width: 1; border.color: on ? Qt.rgba(0.84, 0.71, 0.42, 0.8) : Theme.line
                                            ColumnLayout {
                                                anchors { fill: parent; margins: 12 } spacing: 2
                                                Label { text: modelData.name; color: Theme.bright; font.weight: Font.DemiBold; elide: Text.ElideRight; wrapMode: Text.NoWrap; Layout.fillWidth: true }
                                                Label { text: modelData.sub; font.pixelSize: 12; color: Theme.dim; Layout.fillWidth: true; maximumLineCount: 2; elide: Text.ElideRight }
                                            }
                                            MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: newFrom.current = modelData.id }
                                        }
                                    }
                                }
                            }
                            Group {
                                title: "3. Your idea (you can also tell the AI later)"
                                Field { id: newIdea; multiline: true; Layout.margins: 12
                                        hint: "A feeling and colors, e.g. cosy autumn evening, orange and brown, rounded windows, a thin bar at the top" }
                            }
                            Group {
                                title: "4. Your AI"
                                note: root.aiNote(root.ai)
                                AiPicker { Layout.margins: 12 }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Item { Layout.fillWidth: true }
                                Button { text: "Create only"; icon: 0xf067
                                         enabled_: root.busy === "" && root.newId() !== ""
                                         onClicked: root.create(false) }
                                Button { accent: true; icon: 0xf135; text: "Create and start with " + (root.ais.find(a => a.id === root.ai) || {}).name
                                         enabled_: root.busy === "" && root.newId() !== ""
                                         onClicked: root.create(true) }
                            }
                            Group {
                                title: "Or install a rice someone shared"
                                note: "Its GitHub page (owner/repo or a link) or a folder. Check what it installs on its page first."
                                SRow { first: true; icon: 0xf0ed; title: ""
                                       Field { id: src; Layout.preferredWidth: 420; hint: "owner/repo, https://github.com/… or C:\\…" ; onAccepted: instBt.clicked() }
                                       Button { id: instBt; text: "Install"; onClicked: root.act("Installing…", ["install", src.text], () => src.clear()) } }
                            }
                        }

                        // ===== help =====
                        ColumnLayout {
                            visible: root.page === "help"
                            Layout.fillWidth: true
                            spacing: 22
                            ColumnLayout {
                                spacing: 4
                                Label { text: "How it works"; font.pixelSize: 24; font.weight: Font.DemiBold; color: Theme.bright }
                                Label { Layout.fillWidth: true; color: Theme.dim
                                        text: "You describe the look, an AI writes the rice's files, LARP shows each change at once. Nothing is lost: undo the last change, or go back to any version." }
                            }
                            Group {
                                title: "The steps"
                                SRow { first: true; icon: 0xf067; title: "1. New rice"; sub: "A name and a starting point (a copy of Jade & Tide is the easiest)" }
                                SRow { icon: 0xf135; title: "2. Start with your AI"; sub: "With a free claude.ai account, ChatGPT or Gemini, the rice chat window guides you one step at a time" }
                                SRow { icon: 0xf06e; title: "3. Watch it change"; sub: "The live preview shows each saved change on your desktop. Tell the AI what you see, or send it a screenshot" }
                                SRow { icon: 0xf0e2; title: "4. Undo, keep versions"; sub: "Undo the last answer, save a version you like, restore any of them" }
                                SRow { icon: 0xf030; title: "5. Share it"; sub: "Take a preview, check it, export it, put it on GitHub: a friend installs it from here" }
                            }
                            Group {
                                title: "Which AI?"
                                SRow { first: true; icon: 0xf0ac; title: "A chat in the browser (claude.ai, ChatGPT, Gemini, Le Chat)"
                                       sub: "Free accounts work. Copy and paste only: the rice chat window says what to do. Never paste in that window itself." }
                                SRow { icon: 0xf108; title: "Claude Desktop"; sub: "The AI reads, writes and checks the rice itself. Connected once from here; try it with a free account too" }
                                SRow { icon: 0xf121; title: "An agent (Claude Code, VS Code + Copilot, Cursor, Codex)"; sub: "Works in the rice folder; AGENTS.md tells it the rules" }
                            }
                            Group {
                                title: "The full guide"
                                SRow { first: true; icon: 0xf02d; title: "Make a rice with your AI"; sub: "Every way, step by step, with tips for free accounts"
                                       Button { text: "English"; onClicked: root.quick(["guide", "en"]) }
                                       Button { text: "Français"; onClicked: root.quick(["guide", "fr"]) } }
                            }
                        }
                    }
                }

                // activity
                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#1a2350" }
                Rectangle {
                    Layout.fillWidth: true
                    id: logPane
                    Layout.preferredHeight: logOpen ? 150 : 34
                    color: "#0a1029"
                    // open on tall windows; on small screens it opens when a button runs something
                    property bool logOpen: win.height >= 720
                    Connections { target: root; function onBusyChanged() { if (root.busy !== "") logPane.logOpen = true } }
                    ColumnLayout {
                        anchors { fill: parent; leftMargin: 18; rightMargin: 14; topMargin: 6; bottomMargin: 8 }
                        spacing: 4
                        RowLayout {
                            Layout.fillWidth: true; spacing: 10
                            Icon { code: root.busy !== "" ? 0xf110 : 0xf120; font.pixelSize: 13; color: root.busy !== "" ? Theme.gold : Theme.jade
                                   RotationAnimation on rotation { running: root.busy !== ""; from: 0; to: 360; duration: 1100; loops: Animation.Infinite }
                                   onTextChanged: rotation = 0 }
                            Label { text: root.busy !== "" ? root.busy : "Activity"; font.pixelSize: 12; font.weight: Font.DemiBold; color: root.busy !== "" ? Theme.sand : Theme.dim }
                            Item { Layout.fillWidth: true }
                            Label { text: "Clear"; font.pixelSize: 12; color: lc.containsMouse ? Theme.text : Theme.mute; visible: logPane.logOpen
                                    MouseArea { id: lc; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.quick(["log-clear"]) } }
                            Label { text: logPane.logOpen ? "Hide" : "Show"; font.pixelSize: 12; color: lh.containsMouse ? Theme.text : Theme.mute
                                    MouseArea { id: lh; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: logPane.logOpen = !logPane.logOpen } }
                        }
                        Flickable {
                            id: logFlick
                            visible: logPane.logOpen
                            Layout.fillWidth: true; Layout.fillHeight: true
                            contentHeight: logBody.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                            onContentHeightChanged: contentY = Math.max(0, contentHeight - height)
                            Text {
                                id: logBody
                                width: logFlick.width
                                text: root.logText || "What the buttons do shows here."
                                font.family: "JetBrains Mono"; font.pixelSize: 12; color: root.logText ? Theme.text : Theme.mute
                                wrapMode: Text.Wrap; textFormat: Text.PlainText
                            }
                        }
                    }
                }
            }
        }
    }

    property bool confirmDelete: false
    onSelChanged: confirmDelete = false

    function newId() {
        return newName.text.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
            .replace(/[ _]+/g, "-").replace(/[^a-z0-9-]/g, "").replace(/-+/g, "-").replace(/^-+|-+$/g, "").slice(0, 31)
    }
    function create(andStart) {
        const ideaText = newIdea.text
        act("Making " + root.newId() + "…", ["new", newName.text, newFrom.current], (out) => {
            const id = out.split("\n").pop().trim()
            if (!/^[a-z0-9][a-z0-9-]+$/.test(id)) return
            newName.clear(); newIdea.clear()
            sel = id; page = "rice"
            if (andStart) startTimer.args = ["start", id, ai, ideaText], startTimer.restart()
        })
    }
    Timer { id: startTimer; property var args: []; interval: 300; onTriggered: root.act("Starting…", args, () => { deskProbe.running = true }) }
}

//@ pragma AppId naka-make-rice
// Make a rice — the app of the Ricing extension, in Jade & Tide (the look of the Settings app).
// Opened by `rice make` (the dock, the apps grid, the Nakaniwa menu); a process of its own that exists
// only while the window is open. It reads the state with `app.sh get` and acts with
// `app.sh <action> …`; what the actions print goes to an activity log shown at the bottom.
//   qs ipc -p <this folder> call makerice open [rice]
// Guided: a rice's page always shows ONE "next step" card. Without a session, it asks what the user
// works with (Claude Desktop, claude.ai or another chat in the browser, an agent); with a session
// it shows that AI's steps. With a chat in the browser, rice chat runs without a terminal
// (RICE_CHAT_APP): its YOUR TURN box shows here and the buttons send it keys. The rice's pictures
// and fonts are managed here too (from Windows' pictures, pasted, a link; credits; wallpaper).
// English and French (tr(en, fr)): the language of Nakaniwa or Windows, or the switch in the side bar.
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

ShellRoot {
    id: root
    readonly property string app: decodeURIComponent(Qt.resolvedUrl("app.sh").toString().replace(/^file:\/\//, ""))   // beside this file
    readonly property string logPath: Quickshell.env("HOME") + "/.cache/nakaniwa/make-a-rice.log"
    readonly property string iconPath: Qt.resolvedUrl("naka-make-rice.svg")

    property var st: ({ rices: [], current: "base", ai: "", lang: "en", session: null })
    property string page: "rice"            // rice | new | help | pick
    property string sel: Quickshell.env("NAKA_MAKE_RICE") || ""
    property string asked: sel              // the rice asked for (rice make <id>), to say when it is not there
    property string desk: "unknown"         // Claude Desktop: connected | not-connected | absent | unknown
    property string busy: ""                // what is running (buttons wait)
    property string ai: ""
    property bool loaded: false
    property string curAsset: ""            // rel path of the picture or font selected
    property var pics: []                   // Windows pictures (pick page)
    property var picked: []
    property bool picsLoading: false

    readonly property bool fr: st.lang === "fr"
    function tr(en, frText) { return fr ? frText : en }

    readonly property var yours: st.rices.filter(r => r.kind === "yours")
    readonly property var builtIn: st.rices.filter(r => r.kind !== "yours")
    readonly property var cur: st.rices.find(r => r.id === sel) || null
    readonly property var r: cur || ({})
    readonly property bool mine: r.kind === "yours"
    readonly property var sess: st.session || null
    readonly property var mySess: sess && cur && sess.id === cur.id ? sess : null
    readonly property var curA: (cur && cur.assets ? cur.assets.find(a => a.rel === curAsset) : null) || null
    readonly property string recommended: (desk === "connected" || desk === "not-connected") ? "desktop" : "claude"

    // a shared rice, looked at and not installed yet (app.sh stage): null, { error }, { choices } or what it holds
    property var staged: null
    readonly property bool stagedOk: !!staged && !!staged.id
    function look(source, pick) {
        if (source.trim() === "" || busy !== "") return
        staged = null
        act(tr("Looking at that rice…", "Lecture de ce rice…"), ["stage", source.trim()].concat(pick ? [pick] : []), out => {
            try { root.staged = JSON.parse(out) } catch (e) { root.staged = { error: root.tr("It could not be read (see Activity).", "Il n'a pas pu être lu (voir Activité).") } }
        })
    }
    onStagedChanged: if (staged) toStaged.restart()
    Timer { id: toStaged; interval: 80      // what to read is under the button: bring it into view once laid out
            onTriggered: { const end = Math.max(0, flick.contentHeight - flick.height)
                           flick.contentY = root.stagedOk ? Math.min(end, stagedBox.mapToItem(content, 0, 0).y + 14) : end } }
    function installStaged() {
        act(tr("Installing…", "Installation…"), ["install"], id => {
            if (id === "") { root.staged = { error: root.tr("It could not be installed (see Activity).", "Il n'a pas pu être installé (voir Activité).") }; return }
            root.staged = null; root.sel = id; root.asked = id; root.page = "rice"; flick.contentY = 0
        })
    }
    function codeKind(k) {
        return k === "apply.sh" ? tr("A script, each time it is applied", "Un script, à chaque application")
             : k === "hyprland" ? tr("Lua code inside Hyprland", "Du code Lua dans Hyprland")
             : k === "quickshell" ? tr("Desktop panels (Quickshell)", "Des panneaux du bureau (Quickshell)")
             : k === "scripts" ? tr("Other scripts", "D'autres scripts")
             : tr("Settings that start commands", "Des réglages qui lancent des commandes")
    }
    function why(w) {
        if (!fr) return w
        const m = { "network": "réseau", "administrator rights": "droits administrateur", "Hyprland's Lua runs a command": "lance une commande",
                    "deletes files": "supprime des fichiers", "code made while it runs": "code fabriqué à l'exécution",
                    "personal or startup files": "fichiers personnels ou de démarrage", "Windows": "Windows", "hidden characters": "caractères cachés" }
        return w.split(", ").map(x => m[x] || x).join(", ")
    }

    property string originPick: ""          // own | site | fan | unknown, while answering "Where does it come from?"
    onCurAssetChanged: originPick = ""
    function selectAdded(out) { const l = (out || "").split("\n").filter(x => x.startsWith("assets/")); if (l.length) curAsset = l[0] }
    // the assets of the rice, one section per folder
    function assetFolders() {
        const as = cur && cur.assets ? cur.assets : [], out = []
        const names = { "assets/wallpapers": [tr("Wallpapers", "Fonds d'écran"), 0xf03e], "assets/fonts": [tr("Fonts", "Polices"), 0xf031],
                        "assets/icons": [tr("Icons", "Icônes"), 0xf1fc] }
        for (const a of as) {
            const top = a.folder.split("/").slice(0, 2).join("/")
            let s = out.find(x => x.folder === top)
            if (!s) { s = { folder: top, label: (names[top] || [top.replace("assets/", "")])[0], icon: (names[top] || ["", 0xf07b])[1], items: [] }; out.push(s) }
            s.items.push(a)
        }
        for (const f of ["assets/wallpapers", "assets/fonts", "assets/icons"]) if (!out.some(x => x.folder === f)) out.push({ folder: f, label: names[f][0], icon: names[f][1], items: [] })
        return out
    }
    // none: no credits · private: not to be shared · ok
    function originOf(a) {
        if (!a || !a.credited) return "none"
        const l = (a.license || "").toLowerCase()
        return l === "unknown" || l.indexOf("personal") >= 0 ? "private" : "ok"
    }
    function originText(a) {
        if (!a) return ""
        const o = originOf(a), l = a.license || "", who = a.author && a.author !== "unknown" ? a.author : ""
        if (o === "none") return tr("Its origin is not filled in yet.", "Son origine n'est pas encore remplie.")
        if (l === "own work") return tr("Made by you", "Faite par toi") + (who ? " (" + who + ")" : "") + " ✓"
        if (o === "private") return tr("Just for you: not to be shared as it is", "Pour toi : à ne pas partager telle quelle") + (who ? " · " + who : "")
        return tr("Free picture", "Image libre") + (who ? tr(" by ", " de ") + who : "") + " · " + l + " ✓"
    }
    function saveOrigin(link, author, then) {
        const p = originPick
        let lic = "unknown", who = author || "unknown"
        if (p === "own") { lic = "own work"; who = author || "me" }
        else if (p === "site") {
            const u = link.toLowerCase()
            lic = u.indexOf("unsplash.") >= 0 ? "Unsplash License" : u.indexOf("pexels.") >= 0 ? "Pexels License"
                : u.indexOf("pixabay.") >= 0 ? "Pixabay Content License" : "see source"
            const m = link.match(/unsplash\.com\/@([^/?#]+)/) || link.match(/pexels\.com\/@([^/?#]+)/)
            if (!author && m) who = m[1]
        } else if (p === "fan") lic = "personal use only (not to be shared)"
        act("…", ["credit", r.id, curA.rel, who, lic, link], then)
    }
    function curLookName() { const c = st.current || "base"; return c === "base" ? "Jade & Tide" : ((st.rices.find(x => x.id === c) || {}).name || c) }
    function isChat(id) { return ["claude", "chatgpt", "gemini", "lechat", "otherchat"].indexOf(id) >= 0 }
    function aiName(id) { const a = ais.find(x => x.id === id); return a ? a.name : id }
    function fileUrl(p) { return "file://" + p.split("/").map(encodeURIComponent).join("/") }

    IpcHandler {
        target: "makerice"
        function open(rice: string): void {
            if (rice !== "") { root.sel = rice; root.asked = rice; root.page = "rice" }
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
                    root.ai = root.st.ai || ""
                    if (root.sess && root.yours.some(r => r.id === root.sess.id) && root.sel === "") root.sel = root.sess.id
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
        stdout: StdioCollector { onStreamFinished: {
            root.desk = this.text.trim() || "unknown"
            if (root.ai === "") root.ai = root.recommended
        } }
    }
    Process {
        id: picsProc
        command: [root.app, "pictures"]
        stdout: StdioCollector { onStreamFinished: {
            root.picsLoading = false
            try { root.pics = JSON.parse(this.text) } catch (e) { root.pics = [] }
        } }
    }
    Timer { id: later; interval: 700; onTriggered: probe.running = true }
    Timer { interval: root.sess && root.sess.chat ? 1500 : 4000; running: win.visible; repeat: true
            onTriggered: if (!probe.running) probe.running = true }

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
    function key(k, extra) { quick(["chat", k].concat(extra || [])) }

    // a screenshot for the AI: the window hides while rice chat counts down
    Timer { id: unhide; interval: 5500; onTriggered: win.visible = true }
    function shotForAi() { win.visible = false; key("s"); unhide.restart() }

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
        { id: "desktop", name: "Claude Desktop", icon: 0xf108,
          sub: tr("The Claude app on Windows · Free or Pro · the AI edits your rice itself",
                  "L'appli Claude sur Windows · gratuit ou Pro · l'IA modifie ton rice elle-même") },
        { id: "claude", name: "claude.ai", icon: 0xf0ac,
          sub: tr("Claude in your browser · Free or Pro · copy and paste, step by step",
                  "Claude dans ton navigateur · gratuit ou Pro · copier-coller, pas à pas") },
        { id: "chatgpt", name: "ChatGPT", icon: 0xf0ac,
          sub: tr("In your browser · free or paid", "Dans ton navigateur · gratuit ou payant") },
        { id: "gemini", name: "Gemini", icon: 0xf0ac,
          sub: tr("In your browser · free or paid", "Dans ton navigateur · gratuit ou payant") },
        { id: "lechat", name: "Le Chat", icon: 0xf0ac,
          sub: tr("Mistral, in your browser", "Mistral, dans ton navigateur") },
        { id: "agent", name: tr("An agent or an editor", "Un agent ou un éditeur"), icon: 0xf121,
          sub: "Claude Code, VS Code + Copilot, Cursor, Codex…" },
        { id: "otherchat", name: tr("Another chat", "Un autre chat"), icon: 0xf086,
          sub: tr("DeepSeek, Copilot… you open it yourself", "DeepSeek, Copilot… tu l'ouvres toi-même") }
    ]
    function deskState() {
        if (desk === "connected") return tr("Connected to Nakaniwa", "Connecté à Nakaniwa")
        if (desk === "not-connected") return tr("Found · connected in one click", "Trouvé · se connecte en un clic")
        if (desk === "absent") return tr("Not installed (claude.ai/download)", "Pas installé (claude.ai/download)")
        return ""
    }

    // --- building blocks (the Settings app's, in Jade & Tide) ---------------------------------------
    component Label: Text { font.family: Theme.font; font.pixelSize: 14; color: Theme.text; wrapMode: Text.WordWrap }
    component Icon: Text { property int code: 0; text: Theme.ic(code); font.family: Theme.icons; font.pixelSize: 16; color: Theme.jade }

    component Group: ColumnLayout {
        id: grp
        property string title: ""
        property string note: ""
        property bool accent: false
        default property alias rows: box.data
        Layout.fillWidth: true
        spacing: 8
        Label { visible: grp.title !== ""; text: grp.title; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.gold; leftPadding: 4 }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: box.implicitHeight
            radius: 14; color: grp.accent ? "#172150" : Theme.surface
            border.width: 1; border.color: grp.accent ? Qt.rgba(0.84, 0.71, 0.42, 0.55) : Qt.rgba(0.23, 0.27, 0.47, 0.6)
            ColumnLayout { id: box; width: parent.width; spacing: 0 }
        }
        Label { visible: grp.note !== ""; text: grp.note; Layout.fillWidth: true; font.pixelSize: 12; color: Theme.dim; leftPadding: 4 }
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
                Label { Layout.fillWidth: true; visible: row.title !== ""; text: row.title; textFormat: Text.PlainText; color: Theme.bright }
                Label { Layout.fillWidth: true; visible: row.sub !== ""; text: row.sub; textFormat: Text.PlainText; font.pixelSize: 12; color: Theme.dim }
            }
            RowLayout { id: tail; spacing: 8 }
        }
    }

    // a numbered step of a guide: number (or a check), text, buttons under it
    component Step: Item {
        id: sp
        property string n: ""
        property string title: ""
        property string sub: ""
        property bool done: false
        property bool now: false
        default property alias actions: acts.data
        Layout.fillWidth: true
        implicitHeight: col.implicitHeight + 20
        Rectangle {
            id: dot
            x: 16; y: 12; width: 28; height: 28; radius: 14
            color: sp.done ? Theme.jade : sp.now ? Theme.gold : Theme.surface2
            border.width: sp.done || sp.now ? 0 : 1; border.color: Theme.line
            Text { anchors.centerIn: parent; text: sp.done ? Theme.ic(0xf00c) : sp.n
                   font.family: sp.done ? Theme.icons : Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold
                   color: sp.done || sp.now ? Theme.navy : Theme.dim }
        }
        ColumnLayout {
            id: col
            anchors { left: dot.right; right: parent.right; top: parent.top; leftMargin: 14; rightMargin: 16; topMargin: 14 }
            spacing: 4
            Label { Layout.fillWidth: true; text: sp.title; color: sp.done ? Theme.dim : Theme.bright; font.weight: sp.now ? Font.DemiBold : Font.Normal }
            Label { Layout.fillWidth: true; visible: sp.sub !== ""; text: sp.sub; font.pixelSize: 12; color: Theme.dim }
            Flow { id: acts; Layout.fillWidth: true; Layout.topMargin: children.length ? 4 : 0; spacing: 8 }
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
            Label { text: bt.text; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter; wrapMode: Text.NoWrap
                    color: bt.accent ? Theme.navy : bt.danger ? Theme.red : Theme.text; font.weight: bt.accent ? Font.DemiBold : Font.Normal }
        }
        MouseArea { id: ba; anchors.fill: parent; hoverEnabled: true; enabled: bt.enabled_
                    cursorShape: Qt.PointingHandCursor; onClicked: bt.clicked() }
    }

    // a small choice: chips, one chosen
    component Choice: Flow {
        id: ch
        property var options: []        // [{ v, label }]
        property string value: ""
        signal picked(string v)
        spacing: 6
        Repeater {
            model: ch.options
            delegate: Rectangle {
                required property var modelData
                readonly property bool on: ch.value === modelData.v
                implicitWidth: cl.implicitWidth + 22; implicitHeight: 30; radius: 15
                color: on ? Qt.rgba(0.84, 0.71, 0.42, 0.2) : (cm.containsMouse ? Theme.surface2 : Theme.navy)
                border.width: 1; border.color: on ? Qt.rgba(0.84, 0.71, 0.42, 0.8) : Theme.line
                Label { id: cl; anchors.centerIn: parent; text: modelData.label; font.pixelSize: 12; wrapMode: Text.NoWrap
                        color: parent.on ? Theme.sand : Theme.text }
                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { ch.value = modelData.v; ch.picked(modelData.v) } }
            }
        }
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
        // under the text: a click anywhere in the box puts the cursor there, not only on a line of text
        MouseArea {
            anchors.fill: parent
            onPressed: mouse => {
                const t = fd.multiline ? area : input
                const p = mapToItem(t, mouse.x, mouse.y)
                t.forceActiveFocus()
                t.cursorPosition = fd.multiline ? area.positionAt(p.x, p.y) : input.positionAt(p.x)
            }
        }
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
            text: fd.hint; wrapMode: Text.WordWrap; elide: Text.ElideRight; maximumLineCount: fd.multiline ? 4 : 1
            font.family: Theme.font; font.pixelSize: 14; color: Theme.mute
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; acceptedButtons: Qt.NoButton }
        function focusIt() { if (multiline) area.forceActiveFocus(); else input.forceActiveFocus() }
        function clear() { input.text = ""; area.text = "" }
    }

    component Badge: Rectangle {
        property string text: ""
        property color fg: Theme.navy
        implicitWidth: bdl.implicitWidth + 14; implicitHeight: 20; radius: 10; color: Theme.gold
        Label { id: bdl; anchors.centerIn: parent; text: parent.text; font.pixelSize: 11; font.weight: Font.DemiBold; color: parent.fg; wrapMode: Text.NoWrap }
    }

    // the end of a session: keep this look on the desktop, or go back to the one from before
    component DoneRow: ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        readonly property string prev: root.mySess ? (root.mySess.prev || "") : ""
        readonly property bool canBack: prev !== "" && prev !== root.st.current
        readonly property string prevName: prev === "base" ? "Jade & Tide" : ((root.st.rices.find(x => x.id === prev) || {}).name || prev)
        Label { Layout.fillWidth: true; font.pixelSize: 12; color: Theme.dim
                text: parent.canBack ? root.tr("Finished? Keep this look on your desktop, or go back to " + parent.prevName + ". The rice stays here either way.",
                                               "Fini ? Garde ce look sur ton bureau, ou reviens à " + parent.prevName + ". Le rice reste ici dans les deux cas.")
                                     : root.tr("Finished? The rice stays here; you can go on later.", "Fini ? Le rice reste ici ; tu pourras continuer plus tard.") }
        Flow {
            Layout.fillWidth: true; spacing: 8
            Button { icon: 0xf00c; text: parent.parent.canBack ? root.tr("Done, keep this look", "Fini, garder ce look") : root.tr("I'm done", "J'ai fini")
                     onClicked: root.act(root.tr("Ending the session…", "Fin de la session…"), ["stop"]) }
            Button { visible: parent.parent.canBack; icon: 0xf0e2; text: root.tr("Done, back to ", "Fini, revenir à ") + parent.parent.prevName
                     onClicked: root.act(root.tr("Ending the session…", "Fin de la session…"), ["stop", "back"]) }
        }
    }

    // a thumbnail of a rice: its preview, else its wallpaper, else its colors
    // a picture with round corners. Quickshell's ClippingRectangle needs a shader, and this window
    // is drawn by the CPU (app.sh): a ring in the color behind it covers the corners instead
    component Rounded: Rectangle {
        id: rd
        property color behind: Theme.navy
        default property alias content: rdIn.data
        Item { id: rdIn; anchors.fill: parent; clip: true }
        Rectangle { readonly property int w: Math.ceil(rd.radius * 0.45)
                    anchors.fill: parent; anchors.margins: -w; radius: rd.radius + w
                    color: "transparent"; border.width: w; border.color: rd.behind }
    }
    component Thumb: Rounded {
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
            source: p !== "" ? root.fileUrl(p) + (th.rice.mtime ? "?" + th.rice.mtime : "") : ""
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
                id: card
                required property var modelData
                readonly property bool on: root.ai === modelData.id
                Layout.fillWidth: true; Layout.fillHeight: true   // the cards of a row: same height
                implicitHeight: Math.max(66, cardText.implicitHeight + 20); radius: 12
                color: on ? Qt.rgba(0.84, 0.71, 0.42, 0.16) : (ma.containsMouse ? Theme.surface2 : Theme.navy)
                border.width: 1; border.color: on ? Qt.rgba(0.84, 0.71, 0.42, 0.8) : Theme.line
                RowLayout {
                    anchors { fill: parent; leftMargin: 14; rightMargin: 12 }
                    spacing: 12
                    Icon { code: card.modelData.icon; color: card.on ? Theme.gold : Theme.jade; Layout.preferredWidth: 20; horizontalAlignment: Text.AlignHCenter }
                    ColumnLayout {
                        id: cardText
                        Layout.fillWidth: true; spacing: 1
                        RowLayout {
                            spacing: 8
                            Label { text: card.modelData.name; color: Theme.bright; font.weight: Font.DemiBold; wrapMode: Text.NoWrap }
                            Rectangle { visible: card.modelData.id === root.recommended; implicitWidth: bl.implicitWidth + 12; implicitHeight: 18; radius: 9
                                        color: Qt.rgba(0.36, 0.73, 0.65, 0.22)
                                        Label { id: bl; anchors.centerIn: parent; text: root.tr("Easiest", "Le plus simple"); font.pixelSize: 11; color: Theme.mint; wrapMode: Text.NoWrap } }
                        }
                        Label { Layout.fillWidth: true; text: card.modelData.sub
                                font.pixelSize: 12; color: Theme.dim; maximumLineCount: 2; elide: Text.ElideRight }
                        // its own line: beside the name, it ran over the next card
                        Label { visible: card.modelData.id === "desktop" && root.deskState() !== ""; text: root.deskState()
                                Layout.fillWidth: true; font.pixelSize: 11; wrapMode: Text.NoWrap; elide: Text.ElideRight
                                color: root.desk === "connected" ? Theme.mint : root.desk === "absent" ? Theme.mute : Theme.sky }
                    }
                }
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.ai = card.modelData.id }
            }
        }
    }

    // --- the window -----------------------------------------------------------------------------
    FloatingWindow {
        id: win
        title: "Make a rice"
        implicitWidth: 1140
        implicitHeight: 800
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
                            Label { text: root.tr("Your look for Nakaniwa, with an AI", "Ton look pour Nakaniwa, avec une IA"); font.pixelSize: 11; color: Theme.dim }
                        }
                    }
                    Button { Layout.fillWidth: true; Layout.bottomMargin: 8; accent: true; icon: 0xf067; text: root.tr("New rice", "Nouveau rice"); enabled_: true
                             onClicked: { root.page = "new"; newName.focusIt() } }

                    Flickable {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        contentHeight: list.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                        ColumnLayout {
                            id: list
                            width: parent.width
                            spacing: 3
                            Label { text: root.tr("YOUR RICES", "TES RICES"); font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1; color: Theme.mute; Layout.leftMargin: 8; Layout.topMargin: 4 }
                            Label { visible: root.yours.length === 0 && root.loaded; Layout.fillWidth: true; Layout.leftMargin: 8
                                    text: root.tr("None yet: press New rice.", "Aucun pour l'instant : appuie sur Nouveau rice."); font.pixelSize: 12; color: Theme.dim }
                            Repeater { model: root.yours; delegate: riceRow }
                            Label { text: root.tr("BUILT IN", "FOURNIS AVEC NAKANIWA"); font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1; color: Theme.mute; Layout.leftMargin: 8; Layout.topMargin: 12 }
                            Repeater { model: root.builtIn; delegate: riceRow }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: 40; radius: 12
                        readonly property bool on: root.page === "help"
                        color: on ? Qt.rgba(0.84, 0.71, 0.42, 0.18) : (hh.containsMouse ? Theme.surface : "transparent")
                        RowLayout { anchors { fill: parent; leftMargin: 14 } spacing: 12
                            Icon { code: 0xf059; color: parent.parent.on ? Theme.gold : Theme.jade; font.pixelSize: 15 }
                            Label { text: root.tr("How it works", "Comment ça marche"); color: Theme.text } }
                        MouseArea { id: hh; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.page = "help" }
                    }
                    RowLayout {
                        Layout.fillWidth: true; Layout.leftMargin: 8; spacing: 8
                        Label { Layout.fillWidth: true; text: "Nakaniwa " + (root.st.nakaniwa || ""); font.pixelSize: 11; color: Theme.mute }
                        Choice { options: [{ v: "en", label: "EN" }, { v: "fr", label: "FR" }]; value: root.st.lang || "en"
                                 onPicked: v => { root.st = Object.assign({}, root.st, { lang: v }); root.quick(["lang", v]) } }
                    }
                }
            }
            Component {
                id: riceRow
                Rectangle {
                    required property var modelData
                    readonly property bool on: root.page === "rice" && root.sel === modelData.id
                    readonly property bool working: !!root.sess && root.sess.id === modelData.id
                    Layout.fillWidth: true; implicitHeight: 54; radius: 12
                    color: on ? Qt.rgba(0.84, 0.71, 0.42, 0.18) : (rr.containsMouse ? Theme.surface : "transparent")
                    border.width: on ? 1 : 0; border.color: Qt.rgba(0.84, 0.71, 0.42, 0.55)
                    RowLayout {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 10 }
                        spacing: 10
                        Thumb { rice: modelData; behind: Qt.tint("#0f1638", parent.parent.color); Layout.preferredWidth: 58; Layout.preferredHeight: 36 }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 0
                            Label { Layout.fillWidth: true; text: modelData.name; color: Theme.bright; elide: Text.ElideRight; wrapMode: Text.NoWrap }
                            Label { Layout.fillWidth: true; font.pixelSize: 11; elide: Text.ElideRight; wrapMode: Text.NoWrap
                                    color: parent.parent.parent.working || modelData.live ? Theme.mint : modelData.active ? Theme.gold : Theme.dim
                                    text: parent.parent.parent.working ? "● " + root.tr("With ", "Avec ") + root.aiName(root.sess.ai)
                                          : modelData.live ? "● " + root.tr("Live preview", "Aperçu en direct")
                                          : modelData.active ? "● " + root.tr("On your desktop", "Sur ton bureau")
                                          : (modelData.id !== modelData.name ? modelData.id : (modelData.description || "")) }
                        }
                    }
                    MouseArea { id: rr; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { root.sel = modelData.id; root.page = "rice" } }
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
                        width: Math.min(780, flick.width - 56)
                        spacing: 22

                        // ===== a rice =====
                        ColumnLayout {
                            visible: root.page === "rice" && root.cur !== null
                            Layout.fillWidth: true
                            spacing: 22

                            // preview
                            Thumb {
                                rice: root.cur; behind: win.color
                                Layout.fillWidth: true; Layout.preferredHeight: Math.min(root.mine ? 300 : 380, width * 9 / 16)
                                radius: 16
                                Rectangle { anchors.fill: parent; radius: 16; color: "transparent"; border.width: 1; border.color: Qt.rgba(0.23, 0.27, 0.47, 0.8) }
                                Rectangle {
                                    visible: root.cur && !root.cur.preview
                                    anchors { left: parent.left; bottom: parent.bottom; margins: 12 }
                                    implicitWidth: np.implicitWidth + 20; implicitHeight: 28; radius: 14; color: Qt.rgba(0.04, 0.07, 0.19, 0.8)
                                    Label { id: np; anchors.centerIn: parent; font.pixelSize: 12; color: Theme.text; wrapMode: Text.NoWrap
                                            text: root.mine ? root.tr("Its wallpaper (no screenshot yet: Share it › Take a preview)", "Son fond d'écran (pas encore de capture : Le partager › Prendre un aperçu)")
                                                            : root.tr("Wallpaper of this rice", "Fond d'écran de ce rice") }
                                }
                                Row {
                                    anchors { right: parent.right; top: parent.top; margins: 12 }
                                    spacing: 6
                                    Badge { visible: !!root.r.active; text: root.tr("On your desktop", "Sur ton bureau") }
                                    Badge { visible: !!root.r.live; color: Theme.jade; text: "● " + root.tr("Live", "En direct") }
                                }
                            }

                            // title and the main actions
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 3
                                Label { Layout.fillWidth: true; text: root.r.name || ""; font.pixelSize: 24; font.weight: Font.DemiBold; color: Theme.bright }
                                Label { Layout.fillWidth: true; font.pixelSize: 13; color: Theme.dim
                                        text: (root.r.kind === "yours" ? root.tr("Yours", "À toi") : root.r.kind === "base" ? root.tr("The default look of Nakaniwa", "Le look par défaut de Nakaniwa")
                                                                       : root.tr("Comes with Nakaniwa", "Fourni avec Nakaniwa")) +
                                              (root.r.author ? root.tr(" · by ", " · par ") + root.r.author : "") + (root.r.version ? " · " + root.r.version : "") +
                                              (root.r.source ? root.tr(" · from ", " · depuis ") + root.r.source : "") }
                                Label { Layout.fillWidth: true; visible: !!root.r.description; text: root.r.description || ""; color: Theme.text }
                            }
                            Flow {
                                Layout.fillWidth: true; spacing: 8
                                Button { accent: !root.r.active && !root.mine; icon: root.r.active ? 0xf00c : 0xf04b
                                         text: root.r.active ? root.tr("On your desktop", "Sur ton bureau") : root.tr("Put it on my desktop", "Le mettre sur mon bureau")
                                         enabled_: root.busy === "" && !root.r.active
                                         onClicked: root.act(root.tr("Applying ", "Application de ") + root.r.id + "…", ["apply", root.r.id]) }
                                Button { visible: root.mine && !(root.mySess && root.mySess.chat); icon: root.r.live ? 0xf04c : 0xf06e
                                         text: root.r.live ? root.tr("Stop the live preview", "Arrêter l'aperçu en direct") : root.tr("Live preview", "Aperçu en direct")
                                         onClicked: root.quick(["live", root.r.id, root.r.live ? "off" : "on"]) }
                                Button { visible: !root.mine; accent: true; icon: 0xf0c5; text: root.tr("Make my own from it", "En faire le mien")
                                         onClicked: { root.page = "new"; newFrom.current = root.r.kind === "base" ? "base" : root.r.id; newName.focusIt() } }
                                Button { visible: root.st.current !== "base" && root.r.id !== "base"; icon: 0xf0e2; text: root.tr("Back to Jade & Tide", "Revenir à Jade & Tide")
                                         onClicked: root.act(root.tr("Back to the default look…", "Retour au look par défaut…"), ["reset"]) }
                            }

                            // ---- the next step: what to use, or the steps of the session ----
                            Group {
                                visible: root.mine && !root.mySess
                                accent: true
                                title: root.tr("Next step: work on it with an AI", "Étape suivante : le travailler avec une IA")
                                note: root.sess && root.sess.id !== root.r.id
                                      ? root.tr("You are working on " + root.sess.id + " right now: starting here ends that session.",
                                                "Tu travailles sur " + root.sess.id + " en ce moment : démarrer ici termine cette session.")
                                      : root.tr("A version is saved before each session: you can always go back.",
                                                "Une version est gardée avant chaque session : tu peux toujours revenir en arrière.")
                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.margins: 16; spacing: 12
                                    Label { text: root.tr("1. What should change?", "1. Qu'est-ce qui doit changer ?"); color: Theme.bright; font.weight: Font.DemiBold }
                                    Field { id: idea; multiline: true
                                            hint: root.tr("e.g. warmer colors, a thin bar at the top, my picture as the wallpaper. Empty: the AI asks you.",
                                                          "ex. des couleurs plus chaudes, une barre fine en haut, ma photo en fond d'écran. Vide : l'IA te demande.") }
                                    Label { text: root.tr("2. What do you use?", "2. Tu utilises quoi ?"); color: Theme.bright; font.weight: Font.DemiBold; Layout.topMargin: 4 }
                                    AiPicker {}
                                    Label { Layout.fillWidth: true; visible: root.ai !== "" && !root.r.active; font.pixelSize: 12; color: Theme.sky
                                            text: root.tr("During the session your desktop shows this rice, so you see each change. When you are done, you keep it or go back to " + root.curLookName() + " in one click.",
                                                          "Pendant la session, ton bureau affiche ce rice pour que tu voies chaque changement. À la fin, tu le gardes ou tu reviens à " + root.curLookName() + " en un clic.") }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 10
                                        Label { Layout.fillWidth: true; font.pixelSize: 12; color: Theme.dim
                                                text: root.ai === "desktop" ? (root.desk === "connected"
                                                          ? root.tr("Your first message goes into the clipboard: paste it in a new Claude chat.", "Ton premier message va dans le presse-papiers : colle-le dans une nouvelle conversation Claude.")
                                                          : root.tr("Nakaniwa connects Claude Desktop first (once), then shows you the steps.", "Nakaniwa connecte d'abord Claude Desktop (une fois), puis te montre les étapes."))
                                                      : root.ai === "agent" ? root.tr("Opens nothing: you get the first sentence for your agent and the buttons to open the folder.", "N'ouvre rien : tu as la première phrase pour ton agent et les boutons pour ouvrir le dossier.")
                                                      : root.tr("Opens the chat on Windows. The steps show here: paste, copy the answer, done.", "Ouvre le chat sur Windows. Les étapes s'affichent ici : coller, copier la réponse, c'est tout.") }
                                        Button { accent: true; icon: 0xf135; text: root.tr("Start", "Commencer"); enabled_: root.busy === "" && root.ai !== ""
                                                 onClicked: root.act(root.tr("Starting…", "Démarrage…"), ["start", root.r.id, root.ai, idea.text],
                                                                     () => { idea.clear(); deskProbe.running = true }) }
                                    }
                                }
                            }

                            // with a chat in the browser: rice chat's YOUR TURN box and its keys
                            Group {
                                visible: !!root.mySess && root.isChat(root.mySess.ai)
                                accent: true
                                title: root.tr("Working with ", "En cours avec ") + root.aiName(root.mySess ? root.mySess.ai : "")
                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.margins: 16; spacing: 12
                                    // the helper stopped (closed, crashed)
                                    RowLayout {
                                        visible: !!root.mySess && !root.mySess.chat
                                        Layout.fillWidth: true; spacing: 10
                                        Label { Layout.fillWidth: true; color: Theme.sand
                                                text: root.tr("The chat helper stopped. Start again: you go on where you were (a new chat gets the current files).",
                                                              "L'assistant du chat s'est arrêté. Recommence : tu reprends où tu en étais (une nouvelle conversation reçoit les fichiers actuels).") }
                                        Button { accent: true; icon: 0xf01e; text: root.tr("Start again", "Recommencer")
                                                 onClicked: root.act(root.tr("Starting…", "Démarrage…"), ["start", root.r.id, root.mySess.ai, ""]) }
                                    }
                                    // YOUR TURN
                                    Rectangle {
                                        visible: !!root.mySess && root.mySess.chat
                                        Layout.fillWidth: true
                                        implicitHeight: turn.implicitHeight + 28
                                        radius: 12; color: Qt.rgba(0.84, 0.71, 0.42, 0.10)
                                        border.width: 2; border.color: Theme.gold
                                        ColumnLayout {
                                            id: turn
                                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                                            spacing: 6
                                            RowLayout { spacing: 8
                                                Icon { code: 0xf0a4; color: Theme.gold; font.pixelSize: 14 }
                                                Label { text: root.tr("YOUR TURN", "À TOI"); font.pixelSize: 12; font.weight: Font.Bold; font.letterSpacing: 1.5; color: Theme.gold } }
                                            Repeater {
                                                model: root.mySess && root.mySess.todo.length ? root.mySess.todo
                                                       : [root.tr("Getting ready…", "Préparation…")]
                                                delegate: Label { required property var modelData; Layout.fillWidth: true; text: modelData; color: Theme.bright; font.pixelSize: 15 }
                                            }
                                        }
                                    }
                                    Flow {
                                        visible: !!root.mySess && root.mySess.chat
                                        Layout.fillWidth: true; spacing: 8
                                        Button { visible: root.mySess && root.mySess.ai !== "otherchat"; icon: 0xf08e
                                                 text: root.tr("Open ", "Ouvrir ") + root.aiName(root.mySess ? root.mySess.ai : "")
                                                 onClicked: root.quick(["page", root.mySess.ai]) }
                                        Button { icon: 0xf0c5; text: root.tr("Copy the message again", "Recopier le message"); onClicked: root.key("c") }
                                    }
                                    Label { visible: !!root.mySess && root.mySess.chat; Layout.fillWidth: true; font.pixelSize: 12; color: Theme.dim
                                            text: root.tr("Copy each whole answer with the Copy button under it: Nakaniwa writes the files and your desktop changes at once. Never paste in Nakaniwa.",
                                                          "Copie chaque réponse entière avec le bouton Copier en dessous : Nakaniwa écrit les fichiers et ton bureau change tout de suite. Ne colle jamais dans Nakaniwa.") }

                                    // images copied on Windows, waiting
                                    Rectangle {
                                        visible: !!root.mySess && root.mySess.images.length > 0
                                        Layout.fillWidth: true; implicitHeight: imgAsk.implicitHeight + 24; radius: 12
                                        color: Qt.rgba(0.36, 0.73, 0.65, 0.12); border.width: 1; border.color: Theme.jade
                                        ColumnLayout {
                                            id: imgAsk
                                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                                            spacing: 8
                                            Label { Layout.fillWidth: true; color: Theme.bright
                                                    text: root.tr("You copied a picture. Add it to the rice?", "Tu as copié une image. L'ajouter au rice ?") }
                                            Field { id: imgWhat; hint: root.tr("What for? Empty: the wallpaper, colors taken from it", "Pour quoi ? Vide : le fond d'écran, les couleurs prises dessus") }
                                            Field { id: imgWho; hint: root.tr("Who made it, where from (a link)? Empty: I don't know", "Qui l'a faite, d'où (un lien) ? Vide : je ne sais pas") }
                                            Button { accent: true; icon: 0xf067; text: root.tr("Add to the rice", "Ajouter au rice")
                                                     onClicked: { root.key("i", [imgWhat.text, imgWho.text]); imgWhat.clear(); imgWho.clear() } }
                                        }
                                    }

                                    // the other keys
                                    Label { visible: !!root.mySess && root.mySess.chat; text: root.tr("When you need it", "Quand tu en as besoin"); font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.gold; Layout.topMargin: 4 }
                                    Flow {
                                        visible: !!root.mySess && root.mySess.chat
                                        Layout.fillWidth: true; spacing: 8
                                        Button { icon: 0xf030; text: root.tr("Screenshot for the AI", "Capture pour l'IA"); onClicked: root.shotForAi() }
                                        Button { icon: 0xf04b; text: root.tr("Apply to my desktop", "Appliquer à mon bureau"); onClicked: root.key("a") }
                                        Button { icon: 0xf0e2; text: root.tr("Undo the last answer", "Annuler la dernière réponse"); onClicked: root.key("u") }
                                        Button { icon: 0xf071; text: root.tr("Something is wrong", "Quelque chose ne va pas"); onClicked: root.key("r") }
                                    }
                                    RowLayout {
                                        visible: !!root.mySess && root.mySess.chat
                                        Layout.fillWidth: true; spacing: 8
                                        Field { id: nextIdea; hint: root.tr("Chat long or slow? A new chat, with what to do next", "Chat long ou lent ? Une nouvelle conversation, avec la suite") }
                                        Button { icon: 0xf27a; text: root.tr("New chat", "Nouvelle conversation"); onClicked: { root.key("n", [nextIdea.text]); nextIdea.clear() } }
                                    }
                                    DoneRow { Layout.topMargin: 4 }
                                }
                            }

                            // with Claude Desktop
                            Group {
                                visible: !!root.mySess && root.mySess.ai === "desktop"
                                accent: true
                                title: root.tr("Working with Claude Desktop", "En cours avec Claude Desktop")
                                note: root.tr("Not working? Make sure nakaniwa is ticked in Claude's + menu › Connectors, or use claude.ai in the browser.",
                                              "Ça ne marche pas ? Vérifie que nakaniwa est coché dans le menu + › Connecteurs de Claude, ou passe par claude.ai dans le navigateur.")
                                Step { n: "1"; done: root.desk === "connected"; now: root.desk !== "connected"
                                       title: root.desk === "connected" ? root.tr("Claude Desktop is connected to Nakaniwa", "Claude Desktop est connecté à Nakaniwa")
                                                                        : root.tr("Connect Claude Desktop to Nakaniwa (once)", "Connecter Claude Desktop à Nakaniwa (une fois)")
                                       sub: root.desk === "absent" ? root.tr("Claude Desktop is not installed: get it at claude.ai/download, or use claude.ai in the browser.",
                                                                             "Claude Desktop n'est pas installé : claude.ai/download, ou passe par claude.ai dans le navigateur.") : ""
                                       Button { visible: root.desk !== "connected"; accent: true; icon: 0xf0c1; text: root.tr("Connect", "Connecter")
                                                onClicked: root.act(root.tr("Connecting Claude Desktop…", "Connexion de Claude Desktop…"), ["connect"], () => deskProbe.running = true) } }
                                Step { n: "2"; now: root.desk === "connected"
                                       title: root.tr("Quit Claude Desktop completely, then open it again", "Quitte complètement Claude Desktop, puis rouvre-le")
                                       sub: root.tr("Right-click its icon near the clock › Quit. Only needed after connecting.",
                                                    "Clic droit sur son icône près de l'horloge › Quitter. Seulement après la connexion.")
                                       Button { icon: 0xf08e; text: root.tr("Open Claude Desktop", "Ouvrir Claude Desktop"); onClicked: root.quick(["claude-app"]) } }
                                Step { n: "3"; now: root.desk === "connected"
                                       title: root.tr("A new chat, Ctrl+V, send", "Une nouvelle conversation, Ctrl+V, envoyer")
                                       sub: root.tr("Your first message is in the clipboard. Claude asks to use nakaniwa: allow it.",
                                                    "Ton premier message est dans le presse-papiers. Claude demande à utiliser nakaniwa : autorise-le.")
                                       Button { icon: 0xf0c5; text: root.tr("Copy it again", "Le recopier"); onClicked: root.quick(["copy-first"]) } }
                                Step { n: "4"
                                       title: root.tr("Watch your desktop and ask for more in the same chat", "Regarde ton bureau et demande la suite dans la même conversation")
                                       sub: root.tr("Each change shows at once (live preview). Claude can take screenshots and undo by itself.",
                                                    "Chaque changement s'affiche tout de suite (aperçu en direct). Claude peut faire des captures et annuler tout seul.")
                                       Button { icon: 0xf0ac; text: root.tr("Use claude.ai instead", "Passer par claude.ai")
                                                onClicked: root.act(root.tr("Starting…", "Démarrage…"), ["start", root.r.id, "claude", ""], () => { root.ai = "claude" }) }
                                       }
                                DoneRow { Layout.margins: 16; Layout.topMargin: 4 }
                            }

                            // with an agent
                            Group {
                                visible: !!root.mySess && root.mySess.ai === "agent"
                                accent: true
                                title: root.tr("Working with an agent", "En cours avec un agent")
                                Step { n: "1"; now: true
                                       title: root.tr("Open the rice folder in your agent or editor", "Ouvre le dossier du rice dans ton agent ou ton éditeur")
                                       sub: root.r.edit || ""
                                       Button { visible: !!root.st.code; icon: 0xf121; text: "VS Code"; onClicked: root.quick(["code", root.r.id]) }
                                       Button { icon: 0xf120; text: root.tr("Terminal (claude, codex…)", "Terminal (claude, codex…)"); onClicked: root.quick(["terminal", root.r.id]) }
                                       Button { icon: 0xf07c; text: root.tr("Files", "Fichiers"); onClicked: root.quick(["folder", root.r.edit || root.r.dir]) } }
                                Step { n: "2"
                                       title: root.tr("Paste its first sentence (it is in the clipboard)", "Colle-lui sa première phrase (elle est dans le presse-papiers)")
                                       sub: root.tr("AGENTS.md tells it the rules; each saved change shows at once.", "AGENTS.md lui donne les règles ; chaque changement enregistré s'affiche tout de suite.")
                                       Button { icon: 0xf0c5; text: root.tr("Copy it again", "La recopier"); onClicked: root.quick(["copy-first"]) } }
                                DoneRow { Layout.margins: 16; Layout.topMargin: 4 }
                            }

                            // ---- pictures and fonts: one section per folder of assets/ ----
                            Group {
                                visible: root.mine
                                title: root.tr("Your pictures and fonts", "Tes images et polices")
                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.margins: 16; spacing: 12
                                    Rectangle {
                                        visible: !!root.st.userWallpaper
                                        Layout.fillWidth: true; implicitHeight: uw.implicitHeight + 22; radius: 10
                                        color: Qt.rgba(0.55, 0.77, 1, 0.10); border.width: 1; border.color: Theme.sky
                                        RowLayout { id: uw; anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 12 } spacing: 10
                                            Label { Layout.fillWidth: true; color: Theme.bright; font.pixelSize: 13
                                                    text: root.tr("The wallpaper you chose in Settings › Appearance replaces the rices' own: this rice's wallpaper does not show.",
                                                                  "Le fond d'écran choisi dans Paramètres › Apparence remplace celui des rices : celui de ce rice ne s'affiche pas.") }
                                            Button { accent: true; text: root.tr("Show the rice's", "Afficher celui du rice"); onClicked: root.act("…", ["rice-wallpaper"]) } }
                                    }
                                    Label { Layout.fillWidth: true; font.pixelSize: 12; color: Theme.dim
                                            text: root.tr("Everything the rice uses is kept in it: wallpapers in assets/wallpapers, fonts in assets/fonts, icons in assets/icons. Add them here, Nakaniwa puts each one in the right place, and the AI uses them as they are.",
                                                          "Tout ce que le rice utilise est rangé dedans : les fonds d'écran dans assets/wallpapers, les polices dans assets/fonts, les icônes dans assets/icons. Ajoute-les ici, Nakaniwa met chacun à la bonne place, et l'IA s'en sert tels quels.") }
                                    Flow {
                                        Layout.fillWidth: true; spacing: 8
                                        Button { accent: true; icon: 0xf07c; text: root.tr("Choose files…", "Choisir des fichiers…")
                                                 onClicked: root.act(root.tr("Pick your files in the Windows window (not in front? look at the Windows taskbar)…", "Choisis tes fichiers dans la fenêtre de Windows (pas devant ? regarde la barre des tâches de Windows)…"), ["browse", root.r.id], root.selectAdded) }
                                        Button { icon: 0xf03e; text: root.tr("My recent pictures", "Mes images récentes")
                                                 onClicked: { root.picked = []; root.page = "pick"; root.picsLoading = true; picsProc.running = true } }
                                        Button { icon: 0xf0ea; text: root.tr("Paste a copied picture", "Coller une image copiée")
                                                 onClicked: root.act(root.tr("Adding the copied picture…", "Ajout de l'image copiée…"), ["paste", root.r.id], root.selectAdded) }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        Field { id: link; hint: root.tr("Or a link to a picture or a font (https://…)", "Ou un lien vers une image ou une police (https://…)"); onAccepted: linkBt.clicked() }
                                        Button { id: linkBt; text: root.tr("Add", "Ajouter"); enabled_: root.busy === "" && link.text.startsWith("https://")
                                                 onClicked: root.act(root.tr("Downloading…", "Téléchargement…"), ["add", root.r.id, link.text.trim()], out => { link.clear(); root.selectAdded(out) }) }
                                    }

                                    Repeater {
                                        model: root.assetFolders()
                                        delegate: ColumnLayout {
                                            id: sect
                                            required property var modelData
                                            Layout.fillWidth: true; spacing: 6; Layout.topMargin: 6
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 8
                                                Icon { code: sect.modelData.icon; font.pixelSize: 13 }
                                                Label { text: sect.modelData.label; color: Theme.bright; font.weight: Font.DemiBold; wrapMode: Text.NoWrap }
                                                Label { text: sect.modelData.folder; font.pixelSize: 11; color: Theme.mute; wrapMode: Text.NoWrap }
                                                Item { Layout.fillWidth: true }
                                                Label { text: root.tr("Open this folder in Windows", "Ouvrir ce dossier dans Windows"); font.pixelSize: 12
                                                        color: of.containsMouse ? Theme.sand : Theme.jade; wrapMode: Text.NoWrap
                                                        MouseArea { id: of; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                                    onClicked: root.quick(["asset-folder", root.r.id, sect.modelData.folder]) } }
                                            }
                                            Label { visible: sect.modelData.items.length === 0; Layout.fillWidth: true; font.pixelSize: 12; color: Theme.mute
                                                    text: root.tr("Empty. ", "Vide. ") + (sect.modelData.folder === "assets/fonts" ? root.tr("Fonts (.ttf, .otf) added above land here.", "Les polices (.ttf, .otf) ajoutées plus haut arrivent ici.")
                                                          : sect.modelData.folder === "assets/icons" ? root.tr("Icons (.svg) added above land here.", "Les icônes (.svg) ajoutées plus haut arrivent ici.")
                                                          : root.tr("Pictures added above land here.", "Les images ajoutées plus haut arrivent ici.")) }
                                            Flow {
                                                Layout.fillWidth: true; spacing: 10
                                                Repeater {
                                                    model: sect.modelData.items
                                                    delegate: Rectangle {
                                                        id: tile
                                                        required property var modelData
                                                        readonly property bool on: root.curAsset === modelData.rel
                                                        readonly property string origin: root.originOf(modelData)
                                                        width: 140; height: 116; radius: 10
                                                        color: on ? Qt.rgba(0.84, 0.71, 0.42, 0.16) : (tm.containsMouse ? Theme.surface2 : Theme.navy)
                                                        border.width: on ? 2 : 1; border.color: on ? Theme.gold : Theme.line
                                                        Rounded {
                                                            x: 6; y: 6; width: parent.width - 12; height: 76; radius: 7; color: "#0a1029"; behind: Qt.tint(Theme.navy, tile.color)
                                                            Image { anchors.fill: parent; visible: tile.modelData.image
                                                                    source: tile.modelData.image ? root.fileUrl(tile.modelData.path) + "?" + tile.modelData.mtime : ""
                                                                    fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false; sourceSize.width: 280 }
                                                            Icon { anchors.centerIn: parent; visible: !tile.modelData.image; code: 0xf031; font.pixelSize: 28 }
                                                            Flow { anchors { left: parent.left; right: parent.right; top: parent.top; margins: 5 } spacing: 4
                                                                Badge { visible: tile.modelData.wallpaper; text: root.tr("Wallpaper", "Fond d'écran") }
                                                                Badge { visible: tile.origin === "none"; color: Theme.red; text: root.tr("Where from?", "D'où ?") }
                                                                Badge { visible: tile.origin === "private"; color: Theme.sky; text: root.tr("Just for you", "Pour toi") } }
                                                        }
                                                        Label { x: 8; y: 88; width: parent.width - 16; text: tile.modelData.name; font.pixelSize: 11; color: Theme.text
                                                                elide: Text.ElideMiddle; wrapMode: Text.NoWrap }
                                                        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                                    onClicked: root.curAsset = tile.on ? "" : tile.modelData.rel }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                    Label { visible: root.cur && root.cur.assets && root.cur.assets.length === 0; Layout.fillWidth: true; color: Theme.dim; font.pixelSize: 12
                                            text: root.tr("No picture yet: Choose files… opens your Pictures folder.", "Pas encore d'image : Choisir des fichiers… ouvre ton dossier Images.") }

                                    // the selected one
                                    Rectangle {
                                        visible: root.curA !== null
                                        Layout.fillWidth: true; implicitHeight: selBox.implicitHeight + 28; radius: 12
                                        color: Theme.navy; border.width: 1; border.color: Qt.rgba(0.84, 0.71, 0.42, 0.5)
                                        RowLayout {
                                            id: selBox
                                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                                            spacing: 16
                                            Rounded {
                                                Layout.preferredWidth: 220; Layout.preferredHeight: 140; Layout.alignment: Qt.AlignTop; radius: 8; color: "#0a1029"
                                                Image { anchors.fill: parent; visible: !!root.curA && root.curA.image
                                                        source: root.curA && root.curA.image ? root.fileUrl(root.curA.path) + "?" + root.curA.mtime : ""
                                                        fillMode: Image.PreserveAspectFit; asynchronous: true; cache: false; sourceSize.width: 600 }
                                                Icon { anchors.centerIn: parent; visible: !!root.curA && !root.curA.image; code: 0xf031; font.pixelSize: 40 }
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true; spacing: 8
                                                Label { Layout.fillWidth: true; text: root.curA ? root.curA.name : ""; color: Theme.bright; font.weight: Font.DemiBold; wrapMode: Text.WrapAnywhere }
                                                Image { id: fullSize; visible: false; asynchronous: true
                                                        source: root.curA && root.curA.image ? root.fileUrl(root.curA.path) + "?" + root.curA.mtime : "" }
                                                Label { Layout.fillWidth: true; font.pixelSize: 12; color: Theme.dim
                                                        text: root.curA ? root.curA.rel + " · " + root.curA.kb + " Ko" + (fullSize.status === Image.Ready ? " · " + fullSize.implicitWidth + "×" + fullSize.implicitHeight : "") : "" }
                                                Label { Layout.fillWidth: true; visible: !!root.curA && root.curA.folder.indexOf("wallpaper") >= 0 && fullSize.status === Image.Ready && fullSize.implicitWidth < 1600
                                                        font.pixelSize: 12; color: Theme.sand
                                                        text: root.tr("Small for a wallpaper: it will look blurry. Look for one at least 1920 wide.", "Petite pour un fond d'écran : elle sera floue. Cherches-en une d'au moins 1920 de large.") }
                                                Flow {
                                                    Layout.fillWidth: true; spacing: 8
                                                    Button { visible: !!root.curA && root.curA.image && !root.curA.wallpaper; accent: true; icon: 0xf03e
                                                             text: root.tr("Use as wallpaper", "En fond d'écran")
                                                             onClicked: root.act("…", ["wallpaper", root.r.id, root.curA.rel]) }
                                                    Button { visible: !!root.mySess
                                                             icon: 0xf27a; text: root.tr("Tell the AI", "Le dire à l'IA")
                                                             onClicked: root.act("…", ["tell", root.r.id, tellWhat.text, root.curA.rel], () => tellWhat.clear()) }
                                                    Button { danger: true; icon: 0xf1f8; text: root.tr("Remove", "Retirer")
                                                             onClicked: { const a = root.curA.rel; root.curAsset = ""; root.act("…", ["remove-asset", root.r.id, a]) } }
                                                }
                                                Field { id: tellWhat; visible: !!root.mySess
                                                        hint: root.tr("For the AI: what to do with it (empty: wallpaper + matching colors)", "Pour l'IA : quoi en faire (vide : fond d'écran + couleurs assorties)") }

                                                // where it comes from (its [[credits]])
                                                Rectangle { Layout.fillWidth: true; Layout.topMargin: 6; implicitHeight: 1; color: Theme.line }
                                                Label { Layout.fillWidth: true; color: root.originOf(root.curA) === "none" ? Theme.sand : Theme.mint; font.pixelSize: 13
                                                        text: root.originText(root.curA) }
                                                Label { text: root.tr("Where does it come from?", "D'où vient-elle ?"); font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.gold }
                                                Label { Layout.fillWidth: true; font.pixelSize: 12; color: Theme.dim
                                                        text: root.tr("Nothing changes for you. It only matters if you share the rice: each picture says where it comes from.",
                                                                      "Pour toi, ça ne change rien. Ça compte seulement si tu partages le rice : chaque image dit d'où elle vient.") }
                                                Repeater {
                                                    model: [{ v: "own", t: root.tr("I made it (my photo, my drawing)", "Je l'ai faite (ma photo, mon dessin)") },
                                                            { v: "site", t: root.tr("From a free pictures site (Unsplash, Pexels, Pixabay, Wallhaven…)", "D'un site d'images libres (Unsplash, Pexels, Pixabay, Wallhaven…)") },
                                                            { v: "fan", t: root.tr("From a game, an anime, a film, or a fan art", "D'un jeu, d'un anime, d'un film, ou un fan art") },
                                                            { v: "unknown", t: root.tr("I don't remember", "Je ne sais plus") }]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        readonly property bool on: root.originPick === modelData.v
                                                        Layout.fillWidth: true; implicitHeight: 36; radius: 9
                                                        color: on ? Qt.rgba(0.84, 0.71, 0.42, 0.16) : (om.containsMouse ? Theme.surface2 : "transparent")
                                                        border.width: 1; border.color: on ? Qt.rgba(0.84, 0.71, 0.42, 0.8) : Theme.line
                                                        RowLayout { anchors { fill: parent; leftMargin: 12; rightMargin: 10 } spacing: 10
                                                            Rectangle { width: 14; height: 14; radius: 7; color: "transparent"; border.width: 2; border.color: parent.parent.on ? Theme.gold : Theme.mute
                                                                        Rectangle { anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: Theme.gold; visible: parent.parent.parent.on } }
                                                            Label { Layout.fillWidth: true; text: modelData.t; font.pixelSize: 13; elide: Text.ElideRight; wrapMode: Text.NoWrap } }
                                                        MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.originPick = modelData.v }
                                                    }
                                                }
                                                Field { id: credLink; visible: root.originPick === "site" || root.originPick === "fan"
                                                        hint: root.originPick === "site" ? root.tr("The link of the picture's page (copy it from the browser)", "Le lien de la page de l'image (copie-le depuis le navigateur)")
                                                                                         : root.tr("Where you found it: a link, or the name of the game or anime", "Où tu l'as trouvée : un lien, ou le nom du jeu ou de l'anime") }
                                                Field { id: credAuthor; visible: root.originPick !== "" && root.originPick !== "unknown"
                                                        hint: root.originPick === "own" ? root.tr("Your name or nickname (shown if you share it)", "Ton nom ou pseudo (affiché si tu le partages)")
                                                                                        : root.tr("Its author, if you know it (the name on the page)", "Son auteur, si tu le connais (le nom sur la page)") }
                                                Label { visible: root.originPick === "fan" || root.originPick === "unknown"; Layout.fillWidth: true; font.pixelSize: 12; color: Theme.sky
                                                        text: root.tr("Fine on your desktop. It stays marked Just for you: before sharing the rice, swap it for a free picture (or ask its author).",
                                                                      "Aucun souci sur ton bureau. Elle reste marquée Pour toi : avant de partager le rice, remplace-la par une image libre (ou demande à son auteur).") }
                                                Button { visible: root.originPick !== ""; text: root.tr("Save", "Enregistrer"); icon: 0xf00c
                                                         enabled_: root.busy === "" && (root.originPick !== "site" || credLink.text.trim() !== "")
                                                         onClicked: root.saveOrigin(credLink.text.trim(), credAuthor.text.trim(), () => { credLink.clear(); credAuthor.clear(); root.originPick = "" }) }
                                            }
                                        }
                                    }
                                }
                            }

                            // undo and versions
                            Group {
                                visible: root.mine
                                title: root.tr("Undo and versions", "Annuler et versions")
                                note: root.tr("Versions are copies of the rice's files, kept outside it (the 30 newest). Restoring one saves the current state first.",
                                              "Les versions sont des copies des fichiers du rice, gardées à part (les 30 plus récentes). En restaurer une garde d'abord l'état actuel.")
                                SRow { first: true; icon: 0xf0e2; title: root.tr("Undo the AI's last change", "Annuler le dernier changement de l'IA")
                                       sub: root.tr("The files its last answer wrote (chat in the browser)", "Les fichiers écrits par sa dernière réponse (chat dans le navigateur)")
                                       Button { text: root.tr("Undo", "Annuler"); onClicked: root.act(root.tr("Undoing…", "Annulation…"), ["undo", root.r.id]) } }
                                SRow { icon: 0xf0c7; title: root.tr("Save a version now", "Garder une version maintenant")
                                       Field { id: verName; Layout.preferredWidth: 220; hint: root.tr("Name, e.g. nice bar", "Nom, ex. jolie barre"); onAccepted: saveBt.clicked() }
                                       Button { id: saveBt; text: root.tr("Save", "Garder"); onClicked: root.act("…", ["save", root.r.id, verName.text || root.tr("Saved", "Gardée")], () => verName.clear()) } }
                                Repeater {
                                    model: root.cur && root.cur.versions ? root.cur.versions.slice(0, 8) : []
                                    delegate: SRow {
                                        required property var modelData
                                        icon: 0xf1da; title: modelData.label; sub: modelData.when
                                        Button { text: root.tr("Restore", "Restaurer"); onClicked: root.act(root.tr("Restoring…", "Restauration…"), ["restore", root.r.id, modelData.file]) }
                                        Text { text: Theme.ic(0xf00d); font.family: Theme.icons; font.pixelSize: 13; color: fx.containsMouse ? Theme.red : Theme.mute
                                               MouseArea { id: fx; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                           onClicked: root.quick(["forget", root.r.id, modelData.file]) } }
                                    }
                                }
                            }

                            // share it: three steps
                            Group {
                                visible: root.mine
                                title: root.tr("Share it", "Le partager")
                                Step { n: "1"; done: !!root.r.preview
                                       title: root.tr("Take a preview", "Prendre un aperçu")
                                       sub: root.r.active ? root.tr("The window hides, then a screenshot of your desktop in 3 seconds.", "La fenêtre se cache, puis une capture de ton bureau dans 3 secondes.")
                                                          : root.tr("Put it on your desktop first (the button at the top).", "Mets-le d'abord sur ton bureau (le bouton en haut).")
                                       Button { text: root.tr("Take", "Prendre"); icon: 0xf030; enabled_: root.busy === "" && !!root.r.active
                                                onClicked: { win.visible = false; root.act(root.tr("Screenshot…", "Capture…"), ["shot", root.r.id], () => { win.visible = true }) } } }
                                Step { n: "2"
                                       title: root.tr("Check it", "Le vérifier")
                                       sub: root.tr("Format, files, credits: the activity below says what to fix.", "Format, fichiers, crédits : l'activité en bas dit quoi corriger.")
                                       Button { text: root.tr("Check", "Vérifier"); icon: 0xf00c; onClicked: root.act(root.tr("Checking…", "Vérification…"), ["check", root.r.id]) } }
                                Step { n: "3"
                                       title: root.tr("Export it to Windows", "L'exporter vers Windows")
                                       sub: root.tr("A copy in Documents\\Nakaniwa rices: put it on GitHub or send it to a friend, who installs it from New rice.",
                                                    "Une copie dans Documents\\Nakaniwa rices : mets-la sur GitHub ou envoie-la à un ami, qui l'installe depuis Nouveau rice.")
                                       Button { text: root.tr("Export", "Exporter"); icon: 0xf1e0; onClicked: root.act(root.tr("Exporting…", "Export…"), ["export", root.r.id]) } }
                                Item { implicitHeight: 6 }
                            }

                            // name, files, copy, delete
                            Group {
                                visible: root.mine
                                title: root.tr("More", "Plus")
                                SRow { first: true; icon: 0xf044; title: root.tr("Name and description", "Nom et description")
                                       sub: root.tr("Shown in this list, in the Settings app and to people you share it with", "Affichés dans cette liste, dans Paramètres et aux gens avec qui tu le partages")
                                       clickable: true; onClicked: metaBox.visible = !metaBox.visible }
                                ColumnLayout {
                                    id: metaBox; visible: false
                                    Layout.fillWidth: true; Layout.leftMargin: 52; Layout.rightMargin: 16; Layout.bottomMargin: 14; spacing: 8
                                    Field { id: metaName; hint: root.tr("Name, e.g. Autumn night", "Nom, ex. Nuit d'automne") }
                                    Field { id: metaDesc; hint: root.tr("One line, e.g. Warm browns and orange, a thin bar at the top", "Une ligne, ex. Bruns chauds et orange, une barre fine en haut") }
                                    Button { text: root.tr("Save", "Enregistrer"); onClicked: root.act("…", ["rename-meta", root.r.id, metaName.text, metaDesc.text],
                                                                              () => { metaName.clear(); metaDesc.clear(); metaBox.visible = false }) }
                                }
                                SRow { icon: 0xf07c; title: root.tr("Its files", "Ses fichiers"); sub: root.r.from || root.r.dir || ""
                                       Button { text: root.tr("Files", "Fichiers"); onClicked: root.quick(["folder", root.r.from || root.r.dir]) }
                                       Button { visible: !!root.st.code; text: "VS Code"; onClicked: root.quick(["code", root.r.id]) }
                                       Button { text: root.tr("Terminal", "Terminal"); onClicked: root.quick(["terminal", root.r.id]) } }
                                SRow { icon: 0xf24d; title: root.tr("Duplicate", "Dupliquer")
                                       Field { id: dupName; Layout.preferredWidth: 220; hint: root.tr("Name of the copy", "Nom de la copie") }
                                       Button { text: root.tr("Copy", "Copier"); onClicked: root.act("…", ["duplicate", root.r.id, dupName.text],
                                                                                 (id) => { dupName.clear(); if (id) { root.sel = id.split("\n").pop() } }) } }
                                SRow { icon: 0xf1f8; title: root.confirmDelete ? root.tr("Delete it for good?", "Le supprimer pour de bon ?") : root.tr("Delete", "Supprimer")
                                       sub: root.confirmDelete ? root.tr("Its files go; a last version is kept, found again if you make a rice with the same name",
                                                                         "Ses fichiers partent ; une dernière version est gardée, retrouvée si tu refais un rice du même nom")
                                                               : root.tr("Asks again first", "Redemande d'abord")
                                       Button { visible: root.confirmDelete; text: root.tr("Keep it", "Le garder"); onClicked: root.confirmDelete = false }
                                       Button { danger: true; text: root.confirmDelete ? root.tr("Delete", "Supprimer") : root.tr("Delete…", "Supprimer…")
                                                onClicked: { if (!root.confirmDelete) { root.confirmDelete = true; return }
                                                             root.confirmDelete = false
                                                             const gone = root.r.id
                                                             root.act("…", ["delete", gone], () => {
                                                                 const next = root.yours.find(r => r.id !== gone)
                                                                 root.sel = next ? next.id : ""; root.page = next ? "rice" : "new" }) } } }
                            }
                        }

                        // ===== pick pictures from Windows =====
                        ColumnLayout {
                            visible: root.page === "pick"
                            Layout.fillWidth: true
                            spacing: 18
                            ColumnLayout {
                                spacing: 4
                                Label { text: root.tr("Your pictures", "Tes images"); font.pixelSize: 24; font.weight: Font.DemiBold; color: Theme.bright }
                                Label { Layout.fillWidth: true; color: Theme.dim
                                        text: root.tr("The newest pictures of your Windows Pictures, Downloads and Desktop. Click the ones you want, then Add. Somewhere else? Copy it in the Explorer (Ctrl+C) and use Paste a copied picture.",
                                                      "Les images les plus récentes de tes dossiers Images, Téléchargements et Bureau de Windows. Clique celles que tu veux, puis Ajouter. Ailleurs ? Copie-la dans l'Explorateur (Ctrl+C) et utilise Coller une image copiée.") }
                            }
                            Label { visible: root.picsLoading; text: root.tr("Looking…", "Recherche…"); color: Theme.dim }
                            Label { visible: !root.picsLoading && root.pics.length === 0; Layout.fillWidth: true; color: Theme.sand
                                    text: root.tr("No picture found. Save one in your Pictures folder, or copy it and use Paste a copied picture.",
                                                  "Aucune image trouvée. Enregistre-en une dans ton dossier Images, ou copie-la et utilise Coller une image copiée.") }
                            Flow {
                                Layout.fillWidth: true; spacing: 10
                                Repeater {
                                    model: root.pics
                                    delegate: Rectangle {
                                        id: pt
                                        required property var modelData
                                        readonly property bool on: root.picked.indexOf(modelData.path) >= 0
                                        width: 178; height: 136; radius: 10
                                        color: on ? Qt.rgba(0.84, 0.71, 0.42, 0.18) : (pm.containsMouse ? Theme.surface2 : Theme.navy)
                                        border.width: on ? 2 : 1; border.color: on ? Theme.gold : Theme.line
                                        Rounded {
                                            x: 6; y: 6; width: parent.width - 12; height: 98; radius: 7; color: "#0a1029"; behind: Qt.tint(Theme.navy, pt.color)
                                            Image { anchors.fill: parent; source: root.fileUrl(pt.modelData.path); fillMode: Image.PreserveAspectCrop
                                                    asynchronous: true; sourceSize.width: 340 }
                                            Rectangle { visible: pt.on; anchors { right: parent.right; top: parent.top; margins: 6 } width: 24; height: 24; radius: 12; color: Theme.gold
                                                        Icon { anchors.centerIn: parent; code: 0xf00c; color: Theme.navy; font.pixelSize: 12 } }
                                        }
                                        Label { x: 8; y: 108; width: parent.width - 16; text: pt.modelData.name; font.pixelSize: 11; elide: Text.ElideMiddle; wrapMode: Text.NoWrap }
                                        Label { x: 8; y: 122; width: parent.width - 16; text: pt.modelData.where; font.pixelSize: 10; color: Theme.mute; elide: Text.ElideMiddle; wrapMode: Text.NoWrap }
                                        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.picked = pt.on ? root.picked.filter(p => p !== pt.modelData.path) : root.picked.concat([pt.modelData.path]) }
                                    }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Button { text: root.tr("Back", "Retour"); icon: 0xf060; enabled_: true; onClicked: root.page = "rice" }
                                Item { Layout.fillWidth: true }
                                Label { text: root.picked.length ? root.tr(root.picked.length + " selected", root.picked.length + " choisie(s)") : ""; color: Theme.dim }
                                Button { accent: true; icon: 0xf067; enabled_: root.busy === "" && root.picked.length > 0
                                         text: root.tr("Add to ", "Ajouter à ") + (root.r.name || "")
                                         onClicked: root.act(root.tr("Adding pictures…", "Ajout des images…"), ["add-many", root.r.id].concat(root.picked), out => {
                                             const l = out.split("\n").filter(x => x.startsWith("assets/"))
                                             if (l.length) root.curAsset = l[0]
                                             root.picked = []; root.page = "rice" }) }
                            }
                        }

                        // ===== a new rice =====
                        ColumnLayout {
                            visible: root.page === "new" || (root.page === "rice" && root.cur === null)
                            Layout.fillWidth: true
                            spacing: 22
                            Label {
                                visible: root.loaded && root.asked !== "" && !root.st.rices.some(x => x.id === root.asked)
                                Layout.fillWidth: true; color: Theme.sand
                                text: root.tr("There is no rice called " + root.asked + " (deleted or never made). Make a new one, or pick one on the left.",
                                              "Il n'y a pas de rice appelé " + root.asked + " (supprimé ou jamais créé). Crée-en un, ou choisis-en un à gauche.")
                            }
                            ColumnLayout {
                                spacing: 4
                                Label { text: root.tr("Make a new rice", "Faire un nouveau rice"); font.pixelSize: 24; font.weight: Font.DemiBold; color: Theme.bright }
                                Label { Layout.fillWidth: true; color: Theme.dim
                                        text: root.tr("A rice is a look for Nakaniwa: colors, bar, dock, wallpaper, windows. Four answers and your AI does the rest. Your desktop changes only when you say so, and Jade & Tide is always one click away.",
                                                      "Un rice, c'est un look pour Nakaniwa : couleurs, barre, dock, fond d'écran, fenêtres. Quatre réponses et ton IA fait le reste. Ton bureau ne change que quand tu le dis, et Jade & Tide est toujours à un clic.") }
                            }
                            Group {
                                title: root.tr("1. Its name", "1. Son nom")
                                note: root.newId() === "" ? root.tr("Letters, digits and spaces.", "Lettres, chiffres et espaces.") :
                                      root.st.rices.some(r => r.id === root.newId()) ? root.tr("You already have a rice called ", "Tu as déjà un rice appelé ") + root.newId() + "."
                                                                                      : root.tr("Its folder: ", "Son dossier : ") + root.newId()
                                Field { id: newName; Layout.margins: 12; hint: root.tr("e.g. Autumn night", "ex. Nuit d'automne") }
                            }
                            Group {
                                title: root.tr("2. Start from", "2. Partir de")
                                GridLayout {
                                    id: newFrom
                                    property string current: "base"
                                    Layout.fillWidth: true; Layout.margins: 12
                                    columns: width > 560 ? 3 : 1; columnSpacing: 8; rowSpacing: 8
                                    Repeater {
                                        model: [{ id: "base", name: "Jade & Tide", sub: root.tr("A copy of the default look: dock, top bar, control center. The easiest start.", "Une copie du look par défaut : dock, barre du haut, centre de contrôle. Le plus simple.") },
                                                { id: "template", name: root.tr("A blank template", "Un modèle vierge"), sub: root.tr("A bar (waybar) and a blue night look: more to build yourself.", "Une barre (waybar) et un look bleu nuit : plus à construire toi-même.") }]
                                               .concat(root.st.rices.filter(r => r.kind !== "base").map(r => ({ id: r.id, name: r.name, sub: root.tr("A copy of this rice", "Une copie de ce rice") })))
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
                                title: root.tr("3. Your idea (you can also tell the AI later)", "3. Ton idée (tu peux aussi la dire à l'IA plus tard)")
                                note: root.tr("Your own pictures: add them on the rice's page once it is made (My recent pictures).",
                                              "Tes propres images : ajoute-les sur la page du rice une fois créé (Mes images récentes).")
                                Field { id: newIdea; multiline: true; Layout.margins: 12
                                        hint: root.tr("A feeling and colors, e.g. cosy autumn evening, orange and brown, rounded windows, a thin bar at the top",
                                                      "Une ambiance et des couleurs, ex. soirée d'automne cosy, orange et brun, fenêtres arrondies, une barre fine en haut") }
                            }
                            Group {
                                title: root.tr("4. What do you use?", "4. Tu utilises quoi ?")
                                note: root.tr("Claude Desktop installed? It is the easiest, with a free account too. Otherwise claude.ai in the browser.",
                                              "Claude Desktop installé ? C'est le plus simple, même avec un compte gratuit. Sinon claude.ai dans le navigateur.")
                                AiPicker { Layout.margins: 12 }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Item { Layout.fillWidth: true }
                                Button { text: root.tr("Create only", "Créer seulement"); icon: 0xf067
                                         enabled_: root.busy === "" && root.newId() !== ""
                                         onClicked: root.create(false) }
                                Button { accent: true; icon: 0xf135; text: root.tr("Create and start with ", "Créer et commencer avec ") + root.aiName(root.ai)
                                         enabled_: root.busy === "" && root.newId() !== "" && root.ai !== ""
                                         onClicked: root.create(true) }
                            }
                            Group {
                                title: root.tr("Or install a rice someone shared", "Ou installer un rice partagé")
                                note: root.tr("Its GitHub page (owner/repo or a link) or a folder. Nakaniwa first shows what it installs and runs.",
                                              "Sa page GitHub (owner/repo ou un lien) ou un dossier. Nakaniwa montre d'abord ce qu'il installe et lance.")
                                SRow { first: true; icon: 0xf0ed; title: ""
                                       Field { id: src; Layout.preferredWidth: 420; hint: root.tr("owner/repo, https://github.com/… or C:\\…", "owner/repo, https://github.com/… ou C:\\…"); onAccepted: instBt.clicked() }
                                       Button { id: instBt; text: root.tr("Look at it", "Regarder"); onClicked: root.look(src.text) } }
                                Label { visible: !!root.staged && !!root.staged.error; Layout.fillWidth: true; Layout.margins: 16; Layout.topMargin: 0
                                        text: root.staged && root.staged.error || ""; textFormat: Text.PlainText; color: Theme.red; font.pixelSize: 13 }
                                Repeater {
                                    model: root.staged && root.staged.choices ? root.staged.choices : []
                                    delegate: SRow { required property var modelData
                                        title: modelData.name || modelData.id; sub: modelData.id; clickable: true
                                        onClicked: root.look(src.text, modelData.id) }
                                }
                            }
                            // what a shared rice holds, before it is installed
                            Group {
                                id: stagedBox
                                readonly property var s: root.stagedOk ? root.staged : ({})
                                visible: root.stagedOk
                                accent: true
                                title: root.tr("Install this rice?", "Installer ce rice ?")
                                note: root.tr("This list helps, it does not prove the rest is safe: only install rices from people you trust.",
                                              "Cette liste aide, elle ne prouve pas que le reste est sûr : n'installe que des rices de personnes de confiance.")
                                SRow { first: true; icon: 0xf1fc; title: stagedBox.s.name || ""
                                       sub: root.tr("by ", "par ") + (stagedBox.s.author || "?") + " · " + (stagedBox.s.version || "") + " · " + (stagedBox.s.license || "") + "\n" + (stagedBox.s.description || "") }
                                SRow { visible: !!stagedBox.s.id && (stagedBox.s.replaces || stagedBox.s.as !== stagedBox.s.id); icon: 0xf0c5
                                       title: stagedBox.s.replaces ? root.tr("An update of ", "Une mise à jour de ") + stagedBox.s.as
                                                                   : root.tr("You already have a rice called ", "Tu as déjà un rice appelé ") + stagedBox.s.id
                                       sub: stagedBox.s.replaces ? root.tr("The one you have is kept in its versions", "Celui que tu as est gardé dans ses versions")
                                                                 : root.tr("Yours stays as it is, this one is installed as ", "Le tien ne change pas, celui-ci s'installe sous le nom ") + stagedBox.s.as }
                                SRow { icon: 0xf0ed; title: root.tr("It installs", "Il installe")
                                       sub: [(stagedBox.s.requires || []).concat(stagedBox.s.packages || []).join(", ")].concat(stagedBox.s.downloads || []).filter(x => x !== "").join("\n") || root.tr("Nothing", "Rien") }
                                SRow { icon: 0xf121; title: root.tr("It runs code, with your rights", "Il lance du code, avec tes droits")
                                       sub: (stagedBox.s.code || []).map(c => "• " + root.codeKind(c.kind) + " : " + c.files.slice(0, 4).join(", ") + (c.files.length > 4 ? "… (" + c.files.length + ")" : "")).join("\n") || root.tr("None", "Aucun") }
                                SRow { visible: (stagedBox.s.flags || []).length > 0; icon: 0xf071
                                       title: root.tr("Lines to read first (", "Lignes à lire d'abord (") + (stagedBox.s.flags || []).length + ")"
                                       sub: (stagedBox.s.flags || []).slice(0, 12).map(f => f.file + ":" + f.line + "  [" + root.why(f.why) + "]\n    " + f.text).join("\n")
                                            + ((stagedBox.s.flags || []).length > 12 ? "\n…" : "") }
                                RowLayout { Layout.margins: 12; spacing: 10
                                    Button { icon: 0xf07c; text: root.tr("See its files", "Voir ses fichiers"); onClicked: root.quick(["stage-folder"]) }
                                    Item { Layout.fillWidth: true }
                                    Button { text: root.tr("Cancel", "Annuler"); onClicked: { root.staged = null; root.quick(["unstage"]) } }
                                    Button { accent: true; icon: 0xf0ed; text: root.tr("Install", "Installer"); onClicked: { src.clear(); root.installStaged() } }
                                }
                            }
                        }

                        // ===== help =====
                        ColumnLayout {
                            visible: root.page === "help"
                            Layout.fillWidth: true
                            spacing: 22
                            ColumnLayout {
                                spacing: 4
                                Label { text: root.tr("How it works", "Comment ça marche"); font.pixelSize: 24; font.weight: Font.DemiBold; color: Theme.bright }
                                Label { Layout.fillWidth: true; color: Theme.dim
                                        text: root.tr("You describe the look, an AI writes the rice's files, Nakaniwa shows each change at once. Nothing is lost: undo the last change, or go back to any version.",
                                                      "Tu décris le look, une IA écrit les fichiers du rice, Nakaniwa montre chaque changement tout de suite. Rien n'est perdu : annule le dernier changement, ou reviens à n'importe quelle version.") }
                            }
                            Group {
                                title: root.tr("The steps", "Les étapes")
                                SRow { first: true; icon: 0xf067; title: root.tr("1. New rice", "1. Nouveau rice"); sub: root.tr("A name and a starting point (a copy of Jade & Tide is the easiest)", "Un nom et un point de départ (une copie de Jade & Tide est le plus simple)") }
                                SRow { icon: 0xf135; title: root.tr("2. Start with your AI", "2. Commencer avec ton IA"); sub: root.tr("The rice's page then shows one step at a time, in a gold YOUR TURN box", "La page du rice montre ensuite une étape à la fois, dans un cadre doré À TOI") }
                                SRow { icon: 0xf03e; title: root.tr("3. Bring your pictures", "3. Ajouter tes images"); sub: root.tr("My recent pictures, a copied picture or a link: the AI uses them as they are", "Mes images récentes, une image copiée ou un lien : l'IA s'en sert telles quelles") }
                                SRow { icon: 0xf0e2; title: root.tr("4. Undo, keep versions", "4. Annuler, garder des versions"); sub: root.tr("Undo the last answer, save a version you like, restore any of them", "Annule la dernière réponse, garde une version qui te plaît, restaure n'importe laquelle") }
                                SRow { icon: 0xf1e0; title: root.tr("5. Share it", "5. Le partager"); sub: root.tr("Take a preview, check it, export it: a friend installs it from New rice", "Prends un aperçu, vérifie, exporte : un ami l'installe depuis Nouveau rice") }
                            }
                            Group {
                                title: root.tr("Which AI?", "Quelle IA ?")
                                SRow { first: true; icon: 0xf108; title: root.tr("Claude Desktop (Free or Pro)", "Claude Desktop (gratuit ou Pro)")
                                       sub: root.tr("The easiest: connected once from here, the AI reads, writes and checks the rice itself, and takes screenshots.",
                                                    "Le plus simple : connecté une fois d'ici, l'IA lit, écrit et vérifie le rice elle-même, et fait des captures.") }
                                SRow { icon: 0xf0ac; title: root.tr("claude.ai in the browser (Free or Pro), ChatGPT, Gemini, Le Chat", "claude.ai dans le navigateur (gratuit ou Pro), ChatGPT, Gemini, Le Chat")
                                       sub: root.tr("Copy and paste only, step by step. With a free account, start a new chat when it gets long (the New chat button).",
                                                    "Que du copier-coller, pas à pas. Avec un compte gratuit, ouvre une nouvelle conversation quand elle devient longue (le bouton Nouvelle conversation).") }
                                SRow { icon: 0xf121; title: root.tr("An agent (Claude Code with Pro, VS Code + Copilot, Cursor, Codex)", "Un agent (Claude Code avec Pro, VS Code + Copilot, Cursor, Codex)")
                                       sub: root.tr("Works in the rice folder; AGENTS.md tells it the rules", "Travaille dans le dossier du rice ; AGENTS.md lui donne les règles") }
                            }
                            Group {
                                title: root.tr("The full guide", "Le guide complet")
                                SRow { first: true; icon: 0xf02d; title: root.tr("Make a rice with your AI", "Faire un rice avec ton IA"); sub: root.tr("Every way, step by step, with tips for free accounts", "Toutes les façons, pas à pas, avec des astuces pour les comptes gratuits")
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
                            Label { text: root.busy !== "" ? root.busy : root.tr("Activity", "Activité"); font.pixelSize: 12; font.weight: Font.DemiBold; color: root.busy !== "" ? Theme.sand : Theme.dim }
                            Item { Layout.fillWidth: true }
                            Label { text: root.tr("Clear", "Effacer"); font.pixelSize: 12; color: lc.containsMouse ? Theme.text : Theme.mute; visible: logPane.logOpen
                                    MouseArea { id: lc; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.quick(["log-clear"]) } }
                            Label { text: logPane.logOpen ? root.tr("Hide", "Masquer") : root.tr("Show", "Afficher"); font.pixelSize: 12; color: lh.containsMouse ? Theme.text : Theme.mute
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
                                text: root.logText || root.tr("What the buttons do shows here.", "Ce que font les boutons s'affiche ici.")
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
    onSelChanged: { confirmDelete = false; curAsset = ""; flick.contentY = 0 }
    onPageChanged: flick.contentY = 0   // another page is read from its top

    function newId() {
        return newName.text.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
            .replace(/[ _]+/g, "-").replace(/[^a-z0-9-]/g, "").replace(/-+/g, "-").replace(/^-+|-+$/g, "").slice(0, 31)
    }
    function create(andStart) {
        const ideaText = newIdea.text
        act(tr("Making ", "Création de ") + root.newId() + "…", ["new", newName.text, newFrom.current], (out) => {
            const id = out.split("\n").pop().trim()
            if (!/^[a-z0-9][a-z0-9-]+$/.test(id)) return
            newName.clear(); newIdea.clear()
            sel = id; page = "rice"
            if (andStart) startTimer.args = ["start", id, ai, ideaText], startTimer.restart()
        })
    }
    Timer { id: startTimer; property var args: []; interval: 300; onTriggered: root.act(root.tr("Starting…", "Démarrage…"), args, () => { deskProbe.running = true }) }
}

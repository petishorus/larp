// Activities, as on Ubuntu (Super, or the logo at the left of the bar): the desktops at the top,
// the windows of the current desktop side by side, a search field that finds apps, a sum, pages
// of Settings and files as you type (SearchResults.qml).
// The apps grid (Super+A) is the same view in "apps" mode.
//   click a window: go to it · middle click: close it · drag it onto a desktop: move it there
//   click a desktop: show it · Escape or a click on the background: back to the desktop
// It exists only while open (LazyLoader). The window pictures are taken once, when it opens; on
// WSL Hyprland hands them out after 1 to 3 s (to look into), the app icon shows until then.
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

PanelWindow {
    id: ov
    property string mode: "windows"            // "windows" or "apps"
    signal closeRequested()
    signal modeRequested(string mode)

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Normal        // between the bar and the dock, which stay usable
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "larp-overview"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    property string query: ""
    readonly property bool showApps: mode === "apps" || query.length > 0
    readonly property real sw: screen ? screen.width : 1440      // the screen in layout pixels
    readonly property real sh: screen ? screen.height : 900
    readonly property int activeWs: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1

    function go(cmd) { Hyprland.dispatch(cmd) }
    function wsOf(t) { return t.workspace ? t.workspace.id : -1 }
    readonly property var wsIds: {
        let top = 4
        for (const w of Hyprland.workspaces.values) if (w.id > top) top = w.id
        const l = []
        for (let i = 1; i <= top; i++) l.push(i)
        return l
    }
    function windowsOn(id) {
        return Hyprland.toplevels.values.filter(t => wsOf(t) === id && t.wayland && t.lastIpcObject && t.lastIpcObject.size)
    }
    function close() { ov.closeRequested() }
    function enter() { if (ov.query.length) found.activateCurrent(); else if (ov.showApps) apps.launchCurrent() }

    Component.onCompleted: { Hyprland.refreshToplevels(); Hyprland.refreshWorkspaces(); search.forceActiveFocus() }

    // background: the wallpaper, darkened, over the windows (no blur: it would cost every frame)
    Rectangle {
        id: shade
        anchors.fill: parent
        color: Qt.rgba(0.96, 0.96, 0.96, 0.96)   // not opaque: Hyprland skips drawing windows hidden by an opaque layer, and their pictures would not come
        opacity: 0
        Image {
            anchors.fill: parent
            source: wall.path; fillMode: Image.PreserveAspectCrop
            sourceSize.width: ov.sw; asynchronous: true; opacity: status === Image.Ready ? 0.45 : 0
            Behavior on opacity { NumberAnimation { duration: 200 } }
        }
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent; onClicked: ov.close() }
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: shade.opacity
        scale: 0.98 + 0.02 * shade.opacity

        // search
        Rectangle {
            id: searchBox
            anchors { top: parent.top; topMargin: 16; horizontalCenter: parent.horizontalCenter }
            width: Math.min(460, parent.width - 40); height: 40; radius: 20
            color: Theme.surface
            border.width: 1; border.color: search.activeFocus ? Qt.rgba(0.14, 0.31, 0.64, 0.7) : Theme.line
            Text {
                id: lens
                anchors { left: parent.left; leftMargin: 15; verticalCenter: parent.verticalCenter }
                text: Theme.ic(0xf002); font.family: Theme.icons; font.pixelSize: 14; color: Theme.dim
            }
            TextInput {
                id: search
                anchors { left: lens.right; leftMargin: 10; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                font.family: Theme.font; font.pixelSize: 14; color: Theme.bright
                selectionColor: Theme.second; clip: true
                onTextChanged: ov.query = text
                Keys.onEscapePressed: text.length ? text = "" : ov.close()
                Keys.onReturnPressed: ov.enter()
                Keys.onEnterPressed: ov.enter()
                Keys.onLeftPressed: (e) => { if (ov.showApps && text.length === 0) apps.move(-1, 0); else e.accepted = false }
                Keys.onRightPressed: (e) => { if (ov.showApps && text.length === 0) apps.move(1, 0); else e.accepted = false }
                Keys.onUpPressed: if (text.length) found.move(-1); else if (ov.showApps) apps.move(0, -1)
                Keys.onDownPressed: if (text.length) found.move(1); else if (ov.showApps) apps.move(0, 1)
                Keys.onTabPressed: ov.modeRequested(ov.mode === "apps" ? "windows" : "apps")
            }
            Text {
                anchors { left: lens.right; leftMargin: 10; verticalCenter: parent.verticalCenter }
                visible: search.text.length === 0
                text: Theme.t("Type to search", "Tape pour chercher")
                font.family: Theme.font; font.pixelSize: 14; color: Theme.mute
            }
        }

        // the desktops
        Row {
            id: strip
            visible: !ov.showApps
            anchors { top: searchBox.bottom; topMargin: 18; horizontalCenter: parent.horizontalCenter }
            spacing: 14
            Repeater {
                model: ov.wsIds
                delegate: Rectangle {
                    id: wsThumb
                    required property int modelData
                    readonly property real k: 112 / ov.sh            // layout pixels -> thumbnail
                    width: Math.round(ov.sw * k); height: 112
                    radius: 12; clip: true
                    color: Theme.textOnAccent
                    border.width: modelData === ov.activeWs || drop.containsDrag ? 2 : 1
                    border.color: drop.containsDrag ? Theme.second : (modelData === ov.activeWs ? Theme.accent : Theme.line)
                    Image {
                        anchors.fill: parent; anchors.margins: 1
                        source: wall.path; fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 320; asynchronous: true; opacity: 0.55
                    }
                    Repeater {
                        model: ov.windowsOn(wsThumb.modelData)
                        delegate: Item {
                            required property var modelData
                            readonly property var o: modelData.lastIpcObject
                            x: o.at[0] * wsThumb.k; y: o.at[1] * wsThumb.k
                            width: Math.max(4, o.size[0] * wsThumb.k); height: Math.max(4, o.size[1] * wsThumb.k)
                            // a frame and the app's icon: pictures here would double the captures
                            Rectangle { anchors.fill: parent; radius: 3; color: Theme.surface2; border.width: 1; border.color: Theme.line }
                            Image {
                                readonly property var e: modelData.wayland ? DesktopEntries.heuristicLookup(modelData.wayland.appId) : null
                                anchors.centerIn: parent
                                width: Math.min(22, parent.width - 4); height: width; sourceSize.width: 44; sourceSize.height: 44
                                source: Quickshell.iconPath(e ? e.icon : "", "application-x-executable")
                            }
                        }
                    }
                    Text {
                        anchors { left: parent.left; bottom: parent.bottom; margins: 6 }
                        text: wsThumb.modelData; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold
                        color: wsThumb.modelData === ov.activeWs ? Theme.accent : Theme.dim
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: ov.go("hl.dsp.focus({ workspace = " + wsThumb.modelData + " })") }
                    DropArea {
                        id: drop; anchors.fill: parent; keys: ["larp-window"]
                        onDropped: (d) => {
                            const t = d.source.toplevel
                            ov.go("hl.dsp.window.move({ workspace = " + wsThumb.modelData + ", follow = false, window = \"address:0x" + String(t.address).replace(/^0x/, "") + "\" })")
                            Qt.callLater(() => Hyprland.refreshToplevels())
                        }
                    }
                }
            }
        }

        // the windows of the current desktop, side by side
        Item {
            id: area
            visible: !ov.showApps
            anchors { top: strip.bottom; topMargin: 28; bottom: parent.bottom; bottomMargin: 24; left: parent.left; right: parent.right; leftMargin: 40; rightMargin: 40 }
            readonly property var wins: ov.windowsOn(ov.activeWs)
            // the column count that gives the largest windows; as large either way: side by side
            readonly property var layout: {
                const n = wins.length, gap = 28, title = 30
                if (n === 0 || width <= 0 || height <= 0) return []
                let best = null
                for (let cols = 1; cols <= n; cols++) {
                    const rows = Math.ceil(n / cols)
                    const cw = (width - gap * (cols - 1)) / cols, ch = (height - gap * (rows - 1)) / rows - title
                    let s = 0.72
                    for (const t of wins) s = Math.min(s, cw / t.lastIpcObject.size[0], ch / t.lastIpcObject.size[1])
                    if (!best || s >= best.s) best = { s: s, cols: cols, rows: rows, cw: cw, ch: ch }
                }
                const out = []
                const rowH = best.ch + title + gap
                const top = (height - (best.rows * rowH - gap)) / 2
                for (let r = 0; r < best.rows; r++) {
                    const items = wins.slice(r * best.cols, (r + 1) * best.cols)
                    const rowW = items.reduce((a, t) => a + t.lastIpcObject.size[0] * best.s, 0) + gap * (items.length - 1)
                    let x = (width - rowW) / 2
                    for (const t of items) {
                        const w = t.lastIpcObject.size[0] * best.s, h = t.lastIpcObject.size[1] * best.s
                        out.push({ t: t, x: x, y: top + r * rowH + (best.ch - h) / 2, w: w, h: h })
                        x += w + gap
                    }
                }
                return out
            }
            Text {
                visible: area.wins.length === 0
                anchors.centerIn: parent
                text: Theme.t("No window on this desktop", "Aucune fenêtre sur ce bureau"); font.family: Theme.font; font.pixelSize: 14; color: Theme.dim
            }
            Repeater {
                model: area.layout
                delegate: WindowThumb {
                    required property var modelData
                    toplevel: modelData.t
                    homeX: modelData.x; homeY: modelData.y
                    width: modelData.w; height: modelData.h
                    onChosen: { toplevel.wayland.activate(); ov.close() }
                    onCloseAsked: { toplevel.wayland.close(); Qt.callLater(() => Hyprland.refreshToplevels()) }
                }
            }
        }

        AppGrid {
            id: apps
            visible: ov.showApps && ov.query.length === 0
            anchors { top: searchBox.bottom; topMargin: 24; bottom: parent.bottom; bottomMargin: 16; left: parent.left; right: parent.right; leftMargin: 24; rightMargin: 24 }
            query: ov.query
            onLaunched: ov.close()
        }

        SearchResults {
            id: found
            visible: ov.query.length > 0
            anchors { top: searchBox.bottom; topMargin: 24; bottom: parent.bottom; bottomMargin: 16; left: parent.left; right: parent.right; leftMargin: 24; rightMargin: 24 }
            query: ov.query
            onDone: ov.close()
        }
    }

    // the wallpaper, for the desktop thumbnails
    QtObject {
        id: wall
        property string path: ""
    }
    Process {
        running: true
        command: ["sh", "-c", ". ~/.config/wsl-desktop/full/wallpaper.conf 2>/dev/null; printf %s \"$WP\""]
        stdout: StdioCollector { onStreamFinished: wall.path = this.text ? "file://" + this.text : "" }
    }
}

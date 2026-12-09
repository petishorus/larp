// LARP Settings — Ubuntu's Settings app, in Jade & Tide (record 0018). Opened by larp-settings
// (the gear of the quick settings, the apps grid, the LARP menu); a process of its own that exists
// only while the window is open. It reads the state with `larp-settings get` and changes it with
// `larp-settings set KEY VALUE`; what belongs to Windows (network, sleep, screen) opens Windows'
// own settings page.
//   qs ipc -p <this folder> call settings open [page]
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

ShellRoot {
    id: root
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"
    property string page: Quickshell.env("LARP_SETTINGS_PAGE") || "appearance"
    property var s: ({})
    property var sinks: []
    property var wallpapers: []
    property var rices: []

    readonly property var pages: [
        { id: "network", label: "Network", icon: 0xf0ac },
        { id: "displays", label: "Displays", icon: 0xf108 },
        { id: "sound", label: "Sound", icon: 0xf028 },
        { id: "notifications", label: "Notifications", icon: 0xf0f3 },
        { id: "appearance", label: "Appearance", icon: 0xf1fc },
        { id: "desktop", label: "Desktop & Dock", icon: 0xf009 },
        { id: "apps", label: "Default Apps", icon: 0xf00a },
        { id: "keyboard", label: "Keyboard", icon: 0xf11c },
        { id: "mouse", label: "Mouse & Touchpad", icon: 0xf245 },
        { id: "power", label: "Power", icon: 0xf011 },
        { id: "region", label: "Region & Language", icon: 0xf1ab },
        { id: "datetime", label: "Date & Time", icon: 0xf017 },
        { id: "about", label: "System", icon: 0xf05a }
    ]

    IpcHandler {
        target: "settings"
        function open(page: string): void { if (page !== "") root.page = page; probe.running = true }
    }

    // --- state ----------------------------------------------------------------------------------
    Process {
        id: probe
        running: true
        command: [root.bin + "larp-settings", "get"]
        stdout: StdioCollector { onStreamFinished: root.parse(this.text) }
    }
    Timer { id: later; interval: 500; onTriggered: probe.running = true }

    function parse(t) {
        const s = {}, sinks = [], wps = [], rices = []
        for (const line of t.split("\n")) {
            const i = line.indexOf("=")
            if (i < 0) continue
            const k = line.slice(0, i), v = line.slice(i + 1)
            if (k === "sink") { const p = v.split("\t"); sinks.push({ name: p[0], label: p[1] || p[0] }) }
            else if (k === "wallpapers") wps.push(v)
            else if (k === "rices") { const p = v.split("\t"); rices.push({ id: p[0], label: p[1] || p[0] }) }
            else s[k] = v
        }
        root.s = s; root.sinks = sinks; root.wallpapers = wps; root.rices = rices
    }
    // change a setting: shown at once, read back a moment later (Hyprland reloads for some)
    function set(key, value, wait) {
        const s = Object.assign({}, root.s); s[key] = String(value); root.s = s
        Quickshell.execDetached([root.bin + "larp-settings", "set", key, String(value)])
        later.interval = wait || 500; later.restart()
    }
    function run(cmd) { Quickshell.execDetached(["sh", "-c", cmd]) }
    function windows(uri) { run("/mnt/c/Windows/explorer.exe " + uri) }   // a page of Windows' own Settings

    // --- building blocks (libadwaita's boxed lists, in Jade & Tide) -------------------------------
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
            ColumnLayout {
                id: texts
                Layout.fillWidth: true
                spacing: 2
                Label { Layout.fillWidth: true; text: row.title; color: Theme.bright }
                Label { Layout.fillWidth: true; visible: row.sub !== ""; text: row.sub; font.pixelSize: 12; color: Theme.dim }
            }
            Row_ { id: tail }
        }
    }
    component Row_: RowLayout { spacing: 10 }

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
        signal clicked()
        implicitWidth: btRow.implicitWidth + 28; implicitHeight: 34; radius: 10
        color: accent ? (ba.containsMouse ? Theme.sand : Theme.gold) : (ba.containsMouse ? Theme.line : Theme.surface2)
        Row {
            id: btRow; anchors.centerIn: parent; spacing: 8
            Icon { visible: bt.icon !== 0; code: bt.icon; font.pixelSize: 13; color: bt.accent ? Theme.navy : Theme.jade; anchors.verticalCenter: parent.verticalCenter }
            Label { text: bt.text; font.pixelSize: 13; color: bt.accent ? Theme.navy : Theme.text; anchors.verticalCenter: parent.verticalCenter }
        }
        MouseArea { id: ba; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bt.clicked() }
    }

    // a row of pills, one chosen (Ubuntu's toggle groups / combo rows)
    component Choice: Flow {
        id: ch
        property var options: []          // [{ label, value }]
        property string current: ""
        signal picked(string value)
        spacing: 6
        Repeater {
            model: ch.options
            delegate: Rectangle {
                required property var modelData
                readonly property bool sel: String(modelData.value) === ch.current
                implicitWidth: pl.implicitWidth + 24; implicitHeight: 32; radius: 16
                color: sel ? Qt.rgba(0.84, 0.71, 0.42, 0.28) : (pa.containsMouse ? Theme.surface2 : "transparent")
                border.width: 1; border.color: sel ? Qt.rgba(0.84, 0.71, 0.42, 0.8) : Theme.line
                Label { id: pl; anchors.centerIn: parent; text: modelData.label; font.pixelSize: 13; color: parent.sel ? Theme.sand : Theme.text; font.weight: parent.sel ? Font.DemiBold : Font.Normal }
                MouseArea { id: pa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.picked(String(modelData.value)) }
            }
        }
    }

    component Slider: Item {
        id: sl
        property real value: 0            // 0…1
        property bool live: true          // report while dragging (else on release)
        signal moved(real v)
        implicitWidth: 280; implicitHeight: 28
        Rectangle {
            id: tr; anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3; color: Theme.surface2
            Rectangle { width: tr.width * Math.max(0, Math.min(1, sl.value)); height: parent.height; radius: 3
                gradient: Gradient { orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Theme.jade } GradientStop { position: 1; color: Theme.sky } } }
        }
        Rectangle { x: tr.width * Math.max(0, Math.min(1, sl.value)) - width / 2; anchors.verticalCenter: parent.verticalCenter
                    width: 18; height: 18; radius: 9; color: Theme.bright; border.color: Theme.gold; border.width: 2 }
        MouseArea {
            anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor
            function at(x) { sl.value = Math.max(0, Math.min(1, (x - 6) / tr.width)); if (sl.live) sl.moved(sl.value) }
            onPressed: (e) => at(e.x)
            onPositionChanged: (e) => { if (pressed) at(e.x) }
            onReleased: { if (!sl.live) sl.moved(sl.value) }
        }
    }

    // --- the window ---------------------------------------------------------------------------
    FloatingWindow {
        id: win
        title: "Settings"
        implicitWidth: 1040
        implicitHeight: 720
        color: "#0d1330"
        onClosed: Qt.quit()

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // side bar: the pages
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 264
                color: "#0f1638"
                ColumnLayout {
                    anchors { fill: parent; margins: 14 }
                    spacing: 4
                    RowLayout {
                        Layout.bottomMargin: 12; Layout.leftMargin: 6; spacing: 10
                        Icon { code: 0xf013; font.pixelSize: 20; color: Theme.gold }
                        Label { text: "Settings"; font.pixelSize: 20; font.weight: Font.DemiBold; color: Theme.bright }
                    }
                    Repeater {
                        model: root.pages
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool sel: root.page === modelData.id
                            Layout.fillWidth: true; implicitHeight: 42; radius: 12
                            color: sel ? Qt.rgba(0.84, 0.71, 0.42, 0.18) : (na.containsMouse ? Theme.surface : "transparent")
                            border.width: sel ? 1 : 0; border.color: Qt.rgba(0.84, 0.71, 0.42, 0.55)
                            RowLayout {
                                anchors { fill: parent; leftMargin: 14; rightMargin: 10 }
                                spacing: 12
                                Icon { code: modelData.icon; Layout.preferredWidth: 20; horizontalAlignment: Text.AlignHCenter
                                       color: parent.parent.sel ? Theme.gold : Theme.jade; font.pixelSize: 15 }
                                Label { Layout.fillWidth: true; text: modelData.label; color: parent.parent.sel ? Theme.bright : Theme.text }
                            }
                            MouseArea { id: na; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: { root.page = modelData.id; probe.running = true } }
                        }
                    }
                    Item { Layout.fillHeight: true }
                    Label { text: "LARP " + (root.s.larp || ""); font.pixelSize: 11; color: Theme.mute; Layout.leftMargin: 8 }
                }
            }
            Rectangle { Layout.fillHeight: true; implicitWidth: 1; color: "#1a2350" }

            // the page
            Flickable {
                id: flick
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: content.implicitHeight + 64
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ColumnLayout {
                    id: content
                    x: Math.max(28, (flick.width - width) / 2); y: 28
                    width: Math.min(700, flick.width - 56)
                    spacing: 22
                    Label {
                        text: (root.pages.find(p => p.id === root.page) || {}).label || ""
                        font.pixelSize: 26; font.weight: Font.DemiBold; color: Theme.bright
                    }
                    Loader {
                        Layout.fillWidth: true
                        sourceComponent: ({ network: pNetwork, displays: pDisplays, sound: pSound, notifications: pNotifications,
                                            appearance: pAppearance, desktop: pDesktop, apps: pApps, keyboard: pKeyboard,
                                            mouse: pMouse, power: pPower, region: pRegion, datetime: pDatetime, about: pAbout })[root.page] || pAppearance
                        onLoaded: flick.contentY = 0
                    }
                }
            }
        }
    }

    // --- the pages ------------------------------------------------------------------------------
    Component { id: pNetwork; ColumnLayout { spacing: 22
        Group { note: "On LARP the network is Windows': Wi-Fi, Ethernet, VPN and proxies are set there, and LARP follows."
            SRow { first: true; title: "Connection"; sub: root.s.online === "1" ? "Online, through Windows" : "No answer from the internet"
                  Icon { code: root.s.online === "1" ? 0xf00c : 0xf071; color: root.s.online === "1" ? Theme.jade : Theme.red } }
            SRow { title: "Address of this instance"; sub: root.s.ip || "—" }
            SRow { title: "Wi-Fi, Ethernet, VPN"; sub: "Opens the network page of Windows' Settings"; clickable: true; onClicked: root.windows("ms-settings:network")
                  Icon { code: 0xf08e; color: Theme.dim; font.pixelSize: 13 } }
        }
    } }

    Component { id: pDisplays; ColumnLayout { spacing: 22
        Group { note: "The screen of LARP is its window: its size, refresh rate and scaling follow the window and Windows' scaling."
            SRow { first: true; title: "Screen"; sub: root.s.display || "—" }
            SRow { title: "Scale, resolution, screens"; sub: "Opens Windows' display settings"; clickable: true; onClicked: root.windows("ms-settings:display")
                  Icon { code: 0xf08e; color: Theme.dim; font.pixelSize: 13 } }
        }
        Group { title: "Night Light"; note: "Warmer colors, drawn by the desktop itself (Windows' night light also works, on the whole screen)."
            SRow { first: true; title: "Night Light"; sub: "Less blue light, easier on the eyes in the evening"
                  Toggle { on: root.s.night_light === "1"; onToggled: root.set("night_light", on ? 0 : 1, 1200) } }
            SRow { title: "Warmth"; visible: root.s.night_light === "1"
                  Choice { options: [{ label: "Light", value: 1 }, { label: "Medium", value: 2 }, { label: "Strong", value: 3 }]
                           current: root.s.night_level || "2"; onPicked: (v) => root.set("night_level", v, 1200) } }
        }
    } }

    Component { id: pSound; ColumnLayout { spacing: 22
        Group { title: "Output"
            SRow { first: true; title: "Volume"
                  Icon { code: root.s.muted === "1" ? 0xf026 : 0xf028; color: root.s.muted === "1" ? Theme.mute : Theme.sky
                         MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: root.set("mute", "") } }
                  Slider { value: (Number(root.s.volume) || 0) / 100; onMoved: (v) => root.set("volume", Math.round(v * 100)) }
                  Label { text: (root.s.volume || "0") + "%"; Layout.preferredWidth: 42; horizontalAlignment: Text.AlignRight } }
            SRow { title: "Output device"; visible: root.sinks.length > 1
                  Choice { Layout.maximumWidth: 380; options: root.sinks.map(k => ({ label: k.label, value: k.name }))
                           current: root.s.sink_default || ""; onPicked: (v) => root.set("sink", v) } }
        }
        Group { title: "Input"
            SRow { first: true; title: "Microphone volume"
                  Slider { value: (Number(root.s.mic) || 0) / 100; onMoved: (v) => root.set("mic", Math.round(v * 100)) }
                  Label { text: (root.s.mic || "0") + "%"; Layout.preferredWidth: 42; horizontalAlignment: Text.AlignRight } }
        }
        Group { note: "LARP's sound goes through Windows: its speakers, headphones and microphone are chosen in Windows."
            SRow { first: true; title: "Volume levels of each app"; sub: "Volume Control"; clickable: true; onClicked: root.run("pavucontrol")
                  Icon { code: 0xf105; color: Theme.dim } }
            SRow { title: "Speakers and microphones"; sub: "Opens Windows' sound settings"; clickable: true; onClicked: root.windows("ms-settings:sound")
                  Icon { code: 0xf08e; color: Theme.dim; font.pixelSize: 13 } }
        }
    } }

    Component { id: pNotifications; ColumnLayout { spacing: 22
        Group {
            SRow { first: true; title: "Do Not Disturb"; sub: "Notifications wait quietly; the bell of the bar shows it"
                  Toggle { on: root.s.dnd === "1"; onToggled: root.set("dnd", "") } }
            SRow { title: "Show the last notification again"; sub: "Super+M (again: the one before)"; clickable: true; onClicked: root.run(root.bin + "larp-notify history || makoctl restore")
                  Icon { code: 0xf105; color: Theme.dim } }
        }
    } }

    Component { id: pAppearance; ColumnLayout { spacing: 22
        Group { title: "Style"; note: "Jade & Tide is a dark style: navy, jade and gold, in the desktop and in the apps (GTK 3, GTK 4, Qt, Firefox)."
            SRow { first: true; title: "Look"; sub: "A rice changes the whole look: bar, dock, colors, wallpaper"
                  Choice { options: root.rices.map(r => ({ label: r.label.split(",")[0], value: r.id })); current: root.s.rice || "base"
                           onPicked: (v) => { if (v !== root.s.rice) root.set("rice", v, 6000) } } }
            SRow { visible: root.s.ricing !== "0"; title: "Make your own look"; sub: "Rices: the LARP menu, or rice new in a terminal"; clickable: true; onClicked: root.run(root.bin + "larp-menu rices")
                  Icon { code: 0xf105; color: Theme.dim } }
        }
        Group { title: "Background"; note: root.s.wallpaper_own === "1" ? "Your choice stays when the look changes." : "The look's own background. Images in Pictures show here too."
            Item {
                Layout.fillWidth: true
                implicitHeight: grid.implicitHeight + 28
                Flow {
                    id: grid
                    x: 14; y: 14; width: parent.width - 28; spacing: 12
                    Rectangle {
                        width: 150; height: 92; radius: 10; color: Theme.surface2
                        border.width: root.s.wallpaper_own !== "1" ? 2 : 1
                        border.color: root.s.wallpaper_own !== "1" ? Theme.gold : Theme.line
                        Column { anchors.centerIn: parent; spacing: 4
                            Icon { anchors.horizontalCenter: parent.horizontalCenter; code: 0xf1fc; color: Theme.gold }
                            Label { anchors.horizontalCenter: parent.horizontalCenter; text: "The look's own"; font.pixelSize: 12 } }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.set("wallpaper", "rice", 800) }
                    }
                    Repeater {
                        model: root.wallpapers
                        delegate: Rectangle {
                            required property string modelData
                            readonly property bool sel: root.s.wallpaper_own === "1" && root.s.wallpaper === modelData
                            width: 150; height: 92; radius: 10; color: Theme.surface2; clip: true
                            border.width: sel ? 2 : 0; border.color: Theme.gold
                            Image { anchors.fill: parent; anchors.margins: parent.sel ? 2 : 0; source: "file://" + modelData
                                    fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 300; cache: false }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.set("wallpaper", modelData, 800) }
                        }
                    }
                }
            }
        }
    } }

    Component { id: pDesktop; ColumnLayout { spacing: 22
        Group { title: "Windows"
            SRow { first: true; title: "Tiled windows"; sub: "New windows share the screen instead of floating (Super+T)"
                  Toggle { on: root.s.tiled === "1"; onToggled: root.set("tiled", "") } }
            SRow { title: "Click to focus"; sub: "On: a click gives a window the keyboard (Ubuntu). Off: the pointer does"
                  Toggle { on: root.s.follow_mouse !== "1"; onToggled: root.set("follow_mouse", on ? 1 : 2, 1200) } }
            SRow { title: "Animations"; sub: "Off: windows and desktops change at once (GNOME's Reduce motion)"
                  Toggle { on: root.s.animations !== "0"; onToggled: root.set("animations", on ? 0 : 1, 1200) } }
        }
        Group { title: "Dock"; note: "The dock is the taskbar: click an app to open it or bring it to the front; right-click it to pin it."
            SRow { first: true; title: "Put the dock back as it was"; sub: "Firefox, Files, Terminal, Text Editor"; clickable: true
                  onClicked: root.run("rm -f ~/.config/wsl-desktop/full/dock-pins")
                  Icon { code: 0xf0e2; color: Theme.dim } }
        }
        Group { title: "Shortcuts"
            SRow { first: true; title: "Keyboard shortcuts"; sub: "Super: Activities · Super+A: apps · Super+S: quick settings · Super+D: desktop"
                  clickable: true; onClicked: root.run(root.bin + "larp-menu keys")
                  Icon { code: 0xf105; color: Theme.dim } }
        }
    } }

    Component { id: pApps; ColumnLayout { spacing: 22
        Group { title: "Terminal"; note: "Ctrl+Alt+T, Super+Enter and the menus open this one."
            SRow { first: true; title: "Ghostty"; sub: "Tabs, ligatures, the glow of Jade & Tide"
                  Toggle { on: root.s.terminal === "ghostty"; onToggled: root.set("terminal", "ghostty") } }
            SRow { title: "foot"; sub: "The fastest from key to screen (~15 ms), same colors, no tabs"
                  Toggle { on: root.s.terminal === "foot"; onToggled: root.set("terminal", "foot") } }
        }
        Group { title: "Opened by default"
            SRow { first: true; title: "Web"; sub: "Firefox" }
            SRow { title: "Files"; sub: "Thunar" }
            SRow { title: "Text"; sub: "Text Editor" }
            SRow { title: "Images · PDF · Video"; sub: "Image Viewer (Loupe) · Papers · mpv" }
            SRow { title: "System monitor"; sub: "Resources"; clickable: true; onClicked: root.run("resources")
                  Icon { code: 0xf105; color: Theme.dim } }
        }
    } }

    Component { id: pKeyboard; ColumnLayout { spacing: 22
        Group { title: "Layout"; note: "The layout of your physical keyboard. Automatic: the one Windows uses (switch it in Windows, LARP follows when its window comes back in front). Key repeat, Caps Lock and Num Lock follow Windows."
            SRow { first: true; title: "Keyboard layout"
                  sub: root.s.kb_active ? "In use: " + root.s.kb_active : ""
                  Choice { Layout.maximumWidth: 460
                           options: [{ label: "Automatic", value: "auto" },
                                     { label: "French (AZERTY)", value: "fr" }, { label: "French (AZERTY, AFNOR)", value: "fr:afnor" },
                                     { label: "French (BÉPO)", value: "fr:bepo_afnor" }, { label: "Belgian", value: "be" },
                                     { label: "Swiss French", value: "ch:fr" }, { label: "Canadian French", value: "ca" },
                                     { label: "Canadian Multilingual", value: "ca:multix" },
                                     { label: "English (US)", value: "us" }, { label: "English (US, intl., dead keys)", value: "us:intl" },
                                     { label: "English (UK)", value: "gb" }, { label: "German", value: "de" }, { label: "Swiss German", value: "ch" },
                                     { label: "Spanish", value: "es" }, { label: "Latin American", value: "latam" }, { label: "Italian", value: "it" },
                                     { label: "Portuguese", value: "pt" }, { label: "Brazilian", value: "br" }]
                           current: root.s.kb_layout || "auto"; onPicked: (v) => root.set("kb_layout", v, 700) } }
        }
        Group {
            SRow { first: true; title: "Keyboard shortcuts"; sub: "All of them, in a list"; clickable: true; onClicked: root.run(root.bin + "larp-menu keys")
                  Icon { code: 0xf105; color: Theme.dim } }
        }
    } }

    Component { id: pMouse; ColumnLayout { spacing: 22
        Group { title: "Mouse"
            SRow { first: true; title: "Pointer speed"
                  Label { text: "Slow"; font.pixelSize: 12; color: Theme.dim }
                  Slider { live: false; implicitWidth: 220; value: ((Number(root.s.sensitivity) || 0) + 1) / 2
                           onMoved: (v) => root.set("sensitivity", (v * 2 - 1).toFixed(2), 1200) }
                  Label { text: "Fast"; font.pixelSize: 12; color: Theme.dim } }
            SRow { title: "Natural scrolling"; sub: "The page follows your fingers, like on a phone"
                  Toggle { on: root.s.natural_scroll === "1"; onToggled: root.set("natural_scroll", on ? 0 : 1, 1200) } }
        }
        Group { title: "Touchpad"; note: "Tap to click and gestures come from Windows' touchpad settings."
            SRow { first: true; title: "Natural scrolling"
                  Toggle { on: root.s.touchpad_natural_scroll === "1"; onToggled: root.set("touchpad_natural_scroll", on ? 0 : 1, 1200) } }
            SRow { title: "Touchpad settings"; sub: "Opens Windows' touchpad page"; clickable: true; onClicked: root.windows("ms-settings:devices-touchpad")
                  Icon { code: 0xf08e; color: Theme.dim; font.pixelSize: 13 } }
        }
    } }

    Component { id: pPower; ColumnLayout { spacing: 22
        Group { note: "Sleep, the battery and the screen's timeout are Windows': LARP sleeps and wakes with it."
            SRow { first: true; title: "Power and battery"; sub: "Opens Windows' power settings"; clickable: true; onClicked: root.windows("ms-settings:powersleep")
                  Icon { code: 0xf08e; color: Theme.dim; font.pixelSize: 13 } }
        }
        Group {
            SRow { first: true; title: "Restart or shut down LARP"; sub: "Your Windows session is not touched"; clickable: true; onClicked: root.run(root.bin + "larp-menu power")
                  Icon { code: 0xf011; color: Theme.red } }
        }
    } }

    Component { id: pRegion; ColumnLayout { spacing: 22
        Group { title: "Language"; note: "The language of the apps, their dates and numbers: the apps opened from now on use it (those open now keep theirs until restarted). LARP's own panels stay in English."
            SRow { first: true; title: "Language"
                  Choice { Layout.maximumWidth: 420
                           options: [{ label: "English (US)", value: "en_US.UTF-8" }, { label: "English (UK)", value: "en_GB.UTF-8" },
                                     { label: "Français", value: "fr_FR.UTF-8" }, { label: "Deutsch", value: "de_DE.UTF-8" },
                                     { label: "Español", value: "es_ES.UTF-8" }, { label: "Italiano", value: "it_IT.UTF-8" },
                                     { label: "Português (Brasil)", value: "pt_BR.UTF-8" }]
                           current: root.s.language || "en_US.UTF-8"; onPicked: (v) => root.set("language", v, 1500) } }
        }
        Group {
            SRow { first: true; title: "Keyboard layout"; sub: "In Keyboard (automatic: the one of Windows): it does not change with the language"; clickable: true
                  onClicked: { root.page = "keyboard"; probe.running = true }
                  Icon { code: 0xf105; color: Theme.dim } }
        }
    } }
    Component { id: pDatetime; ColumnLayout { spacing: 22
        SystemClock { id: clk; precision: SystemClock.Seconds }
        Group { note: "The clock and the time zone are Windows': LARP follows them."
            SRow { first: true; title: Qt.formatTime(clk.date, "HH:mm:ss"); sub: Qt.formatDate(clk.date, "dddd d MMMM yyyy") }
            SRow { title: "Time zone"; sub: root.s.timezone || "—" }
            SRow { title: "Date, time and time zone"; sub: "Opens Windows' settings"; clickable: true; onClicked: root.windows("ms-settings:dateandtime")
                  Icon { code: 0xf08e; color: Theme.dim; font.pixelSize: 13 } }
        }
    } }

    Component { id: pAbout; ColumnLayout { spacing: 22
        Rectangle {
            Layout.fillWidth: true; implicitHeight: 120; radius: 16
            gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#141c45" } GradientStop { position: 1; color: "#123a44" } }
            border.width: 1; border.color: Qt.rgba(0.84, 0.71, 0.42, 0.45)
            Column { anchors.centerIn: parent; spacing: 4
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: "LARP"; font.pixelSize: 34; font.weight: Font.Bold; color: Theme.gold }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: "Linux Aesthetic Rice Playground · " + (root.s.larp || ""); font.pixelSize: 13; color: Theme.mint } }
        }
        Group {
            SRow { first: true; title: "Device name"; sub: root.s.host || "—" }
            SRow { title: "System"; sub: (root.s.os || "") + " · packages of " + (root.s.archive || "?") + " · " + (root.s.packages || "?") + " packages" }
            SRow { title: "Desktop"; sub: "Hyprland " + (root.s.hyprland || "") + " · look: " + (root.s.rice || "base") }
            SRow { title: "Kernel"; sub: root.s.kernel || "—" }
        }
        Group { title: "Hardware"
            SRow { first: true; title: "Processor"; sub: root.s.cpu || "—" }
            SRow { title: "Graphics"; sub: root.s.gpu ? root.s.gpu + " (through Windows, Direct3D 12)" : "—" }
            SRow { title: "Memory"; sub: root.s.memory || "—" }
            SRow { title: "Disk"; sub: root.s.disk || "—" }
        }
    } }
}

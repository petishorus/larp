//@ pragma AppId naka-settings
// Nakaniwa Settings — Ubuntu's Settings app, in Jade & Tide (record 0018). Opened by naka-settings
// (the gear of the quick settings, the apps grid, the Nakaniwa menu); a process of its own that exists
// only while the window is open. It reads the state with `naka-settings get` and changes it with
// `naka-settings set KEY VALUE`; what belongs to Windows (network, sleep, screen) opens Windows'
// own settings page.
//   qs ipc -p <this folder> call settings open [page]
//@ pragma AppId naka-settings
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

ShellRoot {
    id: root
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"
    readonly property string art: Quickshell.env("HOME") + "/.local/share/nakaniwa/"
    property string page: Quickshell.env("NAKA_SETTINGS_PAGE") || "appearance"
    property var s: ({})
    property var sinks: []
    property var wallpapers: []
    property var rices: []

    readonly property var pages: [
        { id: "network", label: Theme.t("Network", "Réseau"), icon: 0xf0ac },
        { id: "displays", label: Theme.t("Displays", "Écrans"), icon: 0xf108 },
        { id: "sound", label: Theme.t("Sound", "Son"), icon: 0xf028 },
        { id: "notifications", label: Theme.t("Notifications", "Notifications"), icon: 0xf0f3 },
        { id: "appearance", label: Theme.t("Appearance", "Apparence"), icon: 0xf1fc },
        { id: "desktop", label: Theme.t("Desktop & Dock", "Bureau et dock"), icon: 0xf009 },
        { id: "apps", label: Theme.t("Default Apps", "Applications par défaut"), icon: 0xf00a },
        { id: "keyboard", label: Theme.t("Keyboard", "Clavier"), icon: 0xf11c },
        { id: "mouse", label: Theme.t("Mouse & Touchpad", "Souris et pavé tactile"), icon: 0xf245 },
        { id: "power", label: Theme.t("Power", "Alimentation"), icon: 0xf011 },
        { id: "region", label: Theme.t("Region & Language", "Région et langue"), icon: 0xf1ab },
        { id: "datetime", label: Theme.t("Date & Time", "Date et heure"), icon: 0xf017 },
        { id: "about", label: Theme.t("System", "Système"), icon: 0xf05a }
    ]

    IpcHandler {
        target: "settings"
        function open(page: string): void { if (page !== "") root.page = page; probe.running = true }
    }

    // --- state ----------------------------------------------------------------------------------
    Process {
        id: probe
        running: true
        command: [root.bin + "naka-settings", "get"]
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
        Quickshell.execDetached([root.bin + "naka-settings", "set", key, String(value)])
        later.interval = wait || 500; later.restart()
    }
    function run(cmd) { Quickshell.execDetached(["env", "-u", "QT_QUICK_BACKEND", "sh", "-c", cmd]) }   // that one is for this window only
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

    // a picture with round corners and a line around it. Quickshell's ClippingRectangle needs a shader,
    // and this window is drawn by the CPU (settings.sh): a ring in the color behind covers the corners
    component Rounded: Rectangle {
        id: rd
        property color behind: Theme.surface
        property color line: Theme.line
        property int lineWidth: 1
        default property alias content: rdIn.data
        Item { id: rdIn; anchors.fill: parent; clip: true }
        Rectangle { readonly property int w: Math.ceil(rd.radius * 0.45)
                    anchors.fill: parent; anchors.margins: -w; radius: rd.radius + w
                    color: "transparent"; border.width: w; border.color: rd.behind }
        Rectangle { anchors.fill: parent; radius: rd.radius; color: "transparent"; border.width: rd.lineWidth; border.color: rd.line }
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
        title: Theme.t("Settings", "Paramètres")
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
                        Label { text: Theme.t("Settings", "Paramètres"); font.pixelSize: 20; font.weight: Font.DemiBold; color: Theme.bright }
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
                    Label { text: "Nakaniwa " + (root.s.nakaniwa || ""); font.pixelSize: 11; color: Theme.mute; Layout.leftMargin: 8 }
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
        Group { note: Theme.t("On Nakaniwa the network is Windows': Wi-Fi, Ethernet, VPN and proxies are set there, and Nakaniwa follows.", "Dans Nakaniwa, le réseau est celui de Windows : le Wi-Fi, l'Ethernet, le VPN et les proxys se règlent là-bas, et Nakaniwa suit.")
            SRow { first: true; title: Theme.t("Connection", "Connexion"); sub: root.s.online === "1" ? Theme.t("Online, through Windows", "En ligne, via Windows") : Theme.t("No answer from the internet", "Internet ne répond pas")
                  Icon { code: root.s.online === "1" ? 0xf00c : 0xf071; color: root.s.online === "1" ? Theme.jade : Theme.red } }
            SRow { title: Theme.t("Address of this instance", "Adresse de cette instance"); sub: root.s.ip || "—" }
            SRow { title: "Wi-Fi, Ethernet, VPN"; sub: Theme.t("Opens the network page of Windows' Settings", "Ouvre la page Réseau des Paramètres Windows"); clickable: true; onClicked: root.windows("ms-settings:network")
                  Icon { code: 0xf08e; color: Theme.dim; font.pixelSize: 13 } }
        }
    } }

    Component { id: pDisplays; ColumnLayout { spacing: 22
        Group { note: Theme.t("The screen of Nakaniwa is its window: its size, refresh rate and scaling follow the window and Windows' scaling.", "L'écran de Nakaniwa est sa fenêtre : sa taille, sa fréquence et sa mise à l'échelle suivent la fenêtre et l'échelle de Windows.")
            SRow { first: true; title: Theme.t("Screen", "Écran"); sub: root.s.display || "—" }
            SRow { title: Theme.t("Scale, resolution, screens", "Échelle, résolution, écrans"); sub: Theme.t("Opens Windows' display settings", "Ouvre les paramètres d'affichage de Windows"); clickable: true; onClicked: root.windows("ms-settings:display")
                  Icon { code: 0xf08e; color: Theme.dim; font.pixelSize: 13 } }
        }
        Group { title: Theme.t("Night Light", "Éclairage nocturne"); note: Theme.t("Warmer colors, drawn by the desktop itself (Windows' night light also works, on the whole screen).", "Des couleurs plus chaudes, dessinées par le bureau lui-même (l'éclairage nocturne de Windows marche aussi, sur tout l'écran).")
            SRow { first: true; title: Theme.t("Night Light", "Éclairage nocturne"); sub: Theme.t("Less blue light, easier on the eyes in the evening", "Moins de lumière bleue, plus doux pour les yeux le soir")
                  Toggle { on: root.s.night_light === "1"; onToggled: root.set("night_light", on ? 0 : 1, 1200) } }
            SRow { title: Theme.t("Warmth", "Chaleur"); visible: root.s.night_light === "1"
                  Choice { options: [{ label: Theme.t("Light", "Légère"), value: 1 }, { label: Theme.t("Medium", "Moyenne"), value: 2 }, { label: Theme.t("Strong", "Forte"), value: 3 }]
                           current: root.s.night_level || "2"; onPicked: (v) => root.set("night_level", v, 1200) } }
        }
    } }

    Component { id: pSound; ColumnLayout { spacing: 22
        Group { title: Theme.t("Output", "Sortie")
            SRow { first: true; title: Theme.t("Volume", "Volume")
                  Icon { code: root.s.muted === "1" ? 0xf026 : 0xf028; color: root.s.muted === "1" ? Theme.mute : Theme.sky
                         MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: root.set("mute", "") } }
                  Slider { value: (Number(root.s.volume) || 0) / 100; onMoved: (v) => root.set("volume", Math.round(v * 100)) }
                  Label { text: (root.s.volume || "0") + "%"; Layout.preferredWidth: 42; horizontalAlignment: Text.AlignRight } }
            SRow { title: Theme.t("Output device", "Périphérique de sortie"); visible: root.sinks.length > 1
                  Choice { Layout.maximumWidth: 380; options: root.sinks.map(k => ({ label: k.label, value: k.name }))
                           current: root.s.sink_default || ""; onPicked: (v) => root.set("sink", v) } }
        }
        Group { title: Theme.t("Input", "Entrée")
            SRow { first: true; title: Theme.t("Microphone volume", "Volume du micro")
                  Slider { value: (Number(root.s.mic) || 0) / 100; onMoved: (v) => root.set("mic", Math.round(v * 100)) }
                  Label { text: (root.s.mic || "0") + "%"; Layout.preferredWidth: 42; horizontalAlignment: Text.AlignRight } }
        }
        Group { note: Theme.t("Nakaniwa's sound goes through Windows: its speakers, headphones and microphone are chosen in Windows.", "Le son de Nakaniwa passe par Windows : ses haut-parleurs, casques et micros se choisissent dans Windows.")
            SRow { first: true; title: Theme.t("Volume levels of each app", "Volume de chaque application"); sub: Theme.t("Volume Control", "Contrôle du volume"); clickable: true; onClicked: root.run("pavucontrol")
                  Icon { code: 0xf105; color: Theme.dim } }
            SRow { title: Theme.t("Speakers and microphones", "Haut-parleurs et micros"); sub: Theme.t("Opens Windows' sound settings", "Ouvre les paramètres de son de Windows"); clickable: true; onClicked: root.windows("ms-settings:sound")
                  Icon { code: 0xf08e; color: Theme.dim; font.pixelSize: 13 } }
        }
    } }

    Component { id: pNotifications; ColumnLayout { spacing: 22
        Group {
            SRow { first: true; title: Theme.t("Do Not Disturb", "Ne pas déranger"); sub: Theme.t("Notifications wait quietly; the bell of the bar shows it", "Les notifications attendent sans bruit ; la cloche de la barre l'indique")
                  Toggle { on: root.s.dnd === "1"; onToggled: root.set("dnd", "") } }
            SRow { title: Theme.t("Show the last notification again", "Revoir la dernière notification"); sub: Theme.t("Super+M (again: the one before)", "Super+M (encore : celle d'avant)"); clickable: true; onClicked: root.run(root.bin + "naka-notify history || makoctl restore")
                  Icon { code: 0xf105; color: Theme.dim } }
        }
    } }

    Component { id: pAppearance; ColumnLayout { spacing: 22
        Group { title: Theme.t("Style", "Style"); note: Theme.t("Jade & Tide is a dark style: navy, jade and gold, in the desktop and in the apps (GTK 3, GTK 4, Qt, Firefox).", "Jade & Tide est un style sombre : bleu nuit, jade et or, sur le bureau et dans les applications (GTK 3, GTK 4, Qt, Firefox).")
            SRow { first: true; title: Theme.t("Look", "Look"); sub: Theme.t("A rice changes the whole look: bar, dock, colors, wallpaper", "Un rice change tout le look : barre, dock, couleurs, fond d'écran")
                  Choice { Layout.maximumWidth: 340; options: root.rices.map(r => ({ label: r.label, value: r.id })); current: root.s.rice || "base"
                           onPicked: (v) => { if (v !== root.s.rice) root.set("rice", v, 6000) } } }
            SRow { visible: root.s.ricing !== "0"; title: Theme.t("Make your own look", "Faire ton propre look"); sub: Theme.t("Rices: the Nakaniwa menu, or rice new in a terminal", "Rices : l'appli Make a rice du dock, ou rice new dans un terminal"); clickable: true; onClicked: root.run(root.bin + "naka-menu rices")
                  Icon { code: 0xf105; color: Theme.dim } }
        }
        Group { title: Theme.t("Background", "Fond d'écran"); note: root.s.wallpaper_own === "1" ? Theme.t("Your choice stays when the look changes.", "Ton choix reste quand le look change.") : Theme.t("The look's own background. Images in Pictures show here too.", "Le fond d'écran du look. Les images de Pictures s'affichent ici aussi.")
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
                            Label { anchors.horizontalCenter: parent.horizontalCenter; text: Theme.t("The look's own", "Celui du look"); font.pixelSize: 12 } }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.set("wallpaper", "rice", 800) }
                    }
                    Repeater {
                        model: root.wallpapers
                        delegate: Rounded {
                            required property string modelData
                            readonly property bool sel: root.s.wallpaper_own === "1" && root.s.wallpaper === modelData
                            width: 150; height: 92; radius: 10; color: Theme.surface2
                            lineWidth: sel ? 2 : 1; line: sel ? Theme.gold : Theme.line
                            Image { anchors.fill: parent; source: "file://" + modelData
                                    fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 300; cache: false }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.set("wallpaper", modelData, 800) }
                        }
                    }
                }
            }
        }
    } }

    Component { id: pDesktop; ColumnLayout { spacing: 22
        Group { title: Theme.t("Windows", "Fenêtres")
            SRow { first: true; title: Theme.t("Tiled windows", "Fenêtres en mosaïque"); sub: Theme.t("New windows share the screen instead of floating (Super+T)", "Les nouvelles fenêtres se partagent l'écran au lieu de flotter (Super+T)")
                  Toggle { on: root.s.tiled === "1"; onToggled: root.set("tiled", "") } }
            SRow { title: Theme.t("Click to focus", "Cliquer pour activer"); sub: Theme.t("On: a click gives a window the keyboard (Ubuntu). Off: the pointer does", "Activé : un clic donne le clavier à une fenêtre (Ubuntu). Désactivé : le pointeur suffit")
                  Toggle { on: root.s.follow_mouse !== "1"; onToggled: root.set("follow_mouse", on ? 1 : 2, 1200) } }
            SRow { title: Theme.t("Animations", "Animations"); sub: Theme.t("Off: windows and desktops change at once (GNOME's Reduce motion)", "Désactivé : fenêtres et bureaux changent d'un coup (« Réduire les animations » de GNOME)")
                  Toggle { on: root.s.animations !== "0"; onToggled: root.set("animations", on ? 0 : 1, 1200) } }
        }
        Group { title: Theme.t("Dock", "Dock"); note: Theme.t("The dock is the taskbar: click an app to open it or bring it to the front; right-click it to pin it.", "Le dock est la barre des tâches : clique sur une appli pour l'ouvrir ou la ramener devant ; clic droit pour l'épingler.")
            SRow { first: true; title: Theme.t("Put the dock back as it was", "Remettre le dock comme au début"); sub: Theme.t("Firefox, Files, Terminal, Text Editor", "Firefox, Fichiers, Terminal, Éditeur de texte"); clickable: true
                  onClicked: root.run("rm -f ~/.config/nakaniwa/full/dock-pins")
                  Icon { code: 0xf0e2; color: Theme.dim } }
        }
        Group { title: Theme.t("Shortcuts", "Raccourcis")
            SRow { first: true; title: Theme.t("Keyboard shortcuts", "Raccourcis clavier"); sub: Theme.t("Super: Activities · Super+A: apps · Super+S: quick settings · Super+D: desktop", "Super : Activités · Super+A : applis · Super+S : réglages rapides · Super+D : bureau")
                  clickable: true; onClicked: root.run(root.bin + "naka-menu keys")
                  Icon { code: 0xf105; color: Theme.dim } }
        }
    } }

    Component { id: pApps; ColumnLayout { spacing: 22
        Group { title: Theme.t("Terminal", "Terminal"); note: Theme.t("Ctrl+Alt+T, Super+Enter and the menus open this one.", "Ctrl+Alt+T, Super+Entrée et les menus ouvrent celui-ci.")
            SRow { first: true; title: "Ghostty"; sub: Theme.t("Tabs, ligatures, the glow of Jade & Tide", "Onglets, ligatures, la lueur de Jade & Tide")
                  Toggle { on: root.s.terminal === "ghostty"; onToggled: root.set("terminal", "ghostty") } }
            SRow { title: "foot"; sub: Theme.t("The fastest from key to screen (~15 ms), same colors, no tabs", "Le plus rapide de la touche à l'écran (~15 ms), mêmes couleurs, sans onglets")
                  Toggle { on: root.s.terminal === "foot"; onToggled: root.set("terminal", "foot") } }
        }
        Group { title: Theme.t("Opened by default", "Ouvert par défaut")
            SRow { first: true; title: Theme.t("Web", "Web"); sub: "Firefox" }
            SRow { title: Theme.t("Files", "Fichiers"); sub: "Thunar" }
            SRow { title: Theme.t("Text", "Texte"); sub: Theme.t("Text Editor", "Éditeur de texte") }
            SRow { title: Theme.t("Images · PDF · Video", "Images · PDF · Vidéo"); sub: Theme.t("Image Viewer (Loupe) · Papers · mpv", "Visionneuse d'images (Loupe) · Papers · mpv") }
            SRow { title: Theme.t("System monitor", "Moniteur système"); sub: Theme.t("Resources", "Ressources"); clickable: true; onClicked: root.run("resources")
                  Icon { code: 0xf105; color: Theme.dim } }
        }
    } }

    Component { id: pKeyboard; ColumnLayout { spacing: 22
        Group { title: Theme.t("Layout", "Disposition"); note: Theme.t("The layout of your physical keyboard. Automatic: the one Windows uses (switch it in Windows, Nakaniwa follows when its window comes back in front). Key repeat, Caps Lock and Num Lock follow Windows.", "La disposition de ton clavier physique. Automatique : celle de Windows (change-la dans Windows, Nakaniwa suit quand sa fenêtre revient devant). La répétition des touches, Verr. Maj et Verr. Num suivent Windows.")
            SRow { first: true; title: Theme.t("Keyboard layout", "Disposition du clavier")
                  sub: root.s.kb_active ? Theme.t("In use: ", "Utilisée : ") + root.s.kb_active : ""
                  Choice { Layout.maximumWidth: 460
                           options: [{ label: Theme.t("Automatic", "Automatique"), value: "auto" },
                                     { label: Theme.t("French (AZERTY)", "Français (AZERTY)"), value: "fr" }, { label: Theme.t("French (AZERTY, AFNOR)", "Français (AZERTY, AFNOR)"), value: "fr:afnor" },
                                     { label: Theme.t("French (BÉPO)", "Français (BÉPO)"), value: "fr:bepo_afnor" }, { label: Theme.t("Belgian", "Belge"), value: "be" },
                                     { label: Theme.t("Swiss French", "Suisse romand"), value: "ch:fr" }, { label: Theme.t("Canadian French", "Français canadien"), value: "ca" },
                                     { label: Theme.t("Canadian Multilingual", "Canadien multilingue"), value: "ca:multix" },
                                     { label: Theme.t("English (US)", "Anglais (US)"), value: "us" }, { label: Theme.t("English (US, intl., dead keys)", "Anglais (US, intl., touches mortes)"), value: "us:intl" },
                                     { label: Theme.t("English (UK)", "Anglais (UK)"), value: "gb" }, { label: Theme.t("German", "Allemand"), value: "de" }, { label: Theme.t("Swiss German", "Suisse alémanique"), value: "ch" },
                                     { label: Theme.t("Spanish", "Espagnol"), value: "es" }, { label: Theme.t("Latin American", "Latino-américain"), value: "latam" }, { label: Theme.t("Italian", "Italien"), value: "it" },
                                     { label: Theme.t("Portuguese", "Portugais"), value: "pt" }, { label: Theme.t("Brazilian", "Brésilien"), value: "br" }]
                           current: root.s.kb_layout || "auto"; onPicked: (v) => root.set("kb_layout", v, 700) } }
        }
        Group {
            SRow { first: true; title: Theme.t("Keyboard shortcuts", "Raccourcis clavier"); sub: Theme.t("All of them, in a list", "Tous, dans une liste"); clickable: true; onClicked: root.run(root.bin + "naka-menu keys")
                  Icon { code: 0xf105; color: Theme.dim } }
        }
    } }

    Component { id: pMouse; ColumnLayout { spacing: 22
        Group { title: Theme.t("Mouse", "Souris")
            SRow { first: true; title: Theme.t("Pointer speed", "Vitesse du pointeur")
                  Label { text: Theme.t("Slow", "Lente"); font.pixelSize: 12; color: Theme.dim }
                  Slider { live: false; implicitWidth: 220; value: ((Number(root.s.sensitivity) || 0) + 1) / 2
                           onMoved: (v) => root.set("sensitivity", (v * 2 - 1).toFixed(2), 1200) }
                  Label { text: Theme.t("Fast", "Rapide"); font.pixelSize: 12; color: Theme.dim } }
            SRow { title: Theme.t("Natural scrolling", "Défilement naturel"); sub: Theme.t("The page follows your fingers, like on a phone", "La page suit tes doigts, comme sur un téléphone")
                  Toggle { on: root.s.natural_scroll === "1"; onToggled: root.set("natural_scroll", on ? 0 : 1, 1200) } }
        }
        Group { title: Theme.t("Touchpad", "Pavé tactile"); note: Theme.t("Tap to click and gestures come from Windows' touchpad settings.", "Le tap pour cliquer et les gestes viennent des paramètres du pavé tactile de Windows.")
            SRow { first: true; title: Theme.t("Natural scrolling", "Défilement naturel")
                  Toggle { on: root.s.touchpad_natural_scroll === "1"; onToggled: root.set("touchpad_natural_scroll", on ? 0 : 1, 1200) } }
            SRow { title: Theme.t("Touchpad settings", "Paramètres du pavé tactile"); sub: Theme.t("Opens Windows' touchpad page", "Ouvre la page Pavé tactile de Windows"); clickable: true; onClicked: root.windows("ms-settings:devices-touchpad")
                  Icon { code: 0xf08e; color: Theme.dim; font.pixelSize: 13 } }
        }
    } }

    Component { id: pPower; ColumnLayout { spacing: 22
        Group { note: Theme.t("Sleep, the battery and the screen's timeout are Windows': Nakaniwa sleeps and wakes with it.", "La veille, la batterie et l'extinction de l'écran sont ceux de Windows : Nakaniwa se met en veille et se réveille avec lui.")
            SRow { first: true; title: Theme.t("Power and battery", "Alimentation et batterie"); sub: Theme.t("Opens Windows' power settings", "Ouvre les paramètres d'alimentation de Windows"); clickable: true; onClicked: root.windows("ms-settings:powersleep")
                  Icon { code: 0xf08e; color: Theme.dim; font.pixelSize: 13 } }
        }
        Group {
            SRow { first: true; title: Theme.t("Restart or shut down Nakaniwa", "Redémarrer ou éteindre Nakaniwa"); sub: Theme.t("Your Windows session is not touched", "Ta session Windows n'est pas touchée"); clickable: true; onClicked: root.run(root.bin + "naka-menu power")
                  Icon { code: 0xf011; color: Theme.red } }
        }
    } }

    Component { id: pRegion; ColumnLayout { spacing: 22
        Group { title: Theme.t("Language", "Langue"); note: Theme.t("The language of Nakaniwa and of the apps, their dates and numbers. The bar and the dock change at once; apps already open keep theirs until you open them again.", "La langue de Nakaniwa et des applications, leurs dates et leurs nombres. La barre et le dock changent tout de suite ; les applis déjà ouvertes gardent la leur jusqu'à ce que tu les rouvres.")
            SRow { first: true; title: Theme.t("Language", "Langue")
                  Choice { Layout.maximumWidth: 420
                           options: [{ label: Theme.t("English (US)", "Anglais (US)"), value: "en_US.UTF-8" }, { label: Theme.t("English (UK)", "Anglais (UK)"), value: "en_GB.UTF-8" },
                                     { label: "Français", value: "fr_FR.UTF-8" }, { label: "Deutsch", value: "de_DE.UTF-8" },
                                     { label: "Español", value: "es_ES.UTF-8" }, { label: "Italiano", value: "it_IT.UTF-8" },
                                     { label: "Português (Brasil)", value: "pt_BR.UTF-8" }]
                           current: root.s.language || "en_US.UTF-8"; onPicked: (v) => root.set("language", v, 1500) } }
        }
        Group {
            SRow { first: true; title: Theme.t("Keyboard layout", "Disposition du clavier"); sub: Theme.t("In Keyboard (automatic: the one of Windows): it does not change with the language", "Dans Clavier (automatique : celle de Windows) : elle ne change pas avec la langue"); clickable: true
                  onClicked: { root.page = "keyboard"; probe.running = true }
                  Icon { code: 0xf105; color: Theme.dim } }
        }
    } }
    Component { id: pDatetime; ColumnLayout { spacing: 22
        SystemClock { id: clk; precision: SystemClock.Seconds }
        Group { note: Theme.t("The clock and the time zone are Windows': Nakaniwa follows them.", "L'horloge et le fuseau horaire sont ceux de Windows : Nakaniwa les suit.")
            SRow { first: true; title: Qt.formatTime(clk.date, "HH:mm:ss"); sub: Qt.formatDate(clk.date, "dddd d MMMM yyyy") }
            SRow { title: Theme.t("Time zone", "Fuseau horaire"); sub: root.s.timezone || "—" }
            SRow { title: Theme.t("Date, time and time zone", "Date, heure et fuseau horaire"); sub: Theme.t("Opens Windows' settings", "Ouvre les paramètres de Windows"); clickable: true; onClicked: root.windows("ms-settings:dateandtime")
                  Icon { code: 0xf08e; color: Theme.dim; font.pixelSize: 13 } }
        }
    } }

    Component { id: pAbout; ColumnLayout { spacing: 22
        // the key visual of Nakaniwa, its logo and its version
        Rounded {
            Layout.fillWidth: true; implicitHeight: 168; radius: 16; color: Theme.surface
            behind: win.color; line: Qt.rgba(0.84, 0.71, 0.42, 0.45)
            Image { anchors.fill: parent; source: "file://" + root.art + "assets/wallpapers/naka-jade-tide.jpg"
                    fillMode: Image.PreserveAspectCrop; verticalAlignment: Image.AlignBottom; asynchronous: true; sourceSize.width: 1400 }
            Rectangle { anchors.fill: parent
                gradient: Gradient { orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#e60b1230" } GradientStop { position: 0.75; color: "#000b1230" } } }
            Row {
                anchors { left: parent.left; leftMargin: 28; verticalCenter: parent.verticalCenter }
                spacing: 20
                Image { source: "file://" + root.art + "box/desktop/icons/nakaniwa.png"; width: 84; height: 84; smooth: true; mipmap: true; anchors.verticalCenter: parent.verticalCenter }
                Column { anchors.verticalCenter: parent.verticalCenter; spacing: 3
                    Label { text: "Nakaniwa"; font.pixelSize: 32; font.weight: Font.Bold; color: Theme.bright }
                    Label { text: Theme.t("A Linux garden inside Windows", "Un jardin Linux dans Windows"); font.pixelSize: 13; color: Theme.text }
                    Label { text: "Version " + (root.s.nakaniwa || ""); font.pixelSize: 12; color: Theme.sand } }
            }
        }
        Group {
            SRow { first: true; title: Theme.t("Device name", "Nom de l'appareil"); sub: root.s.host || "—" }
            SRow { title: Theme.t("System", "Système"); sub: (root.s.os || "") + Theme.t(" · packages of ", " · paquets du ") + (root.s.archive || "?") + " · " + (root.s.packages || "?") + Theme.t(" packages", " paquets") }
            SRow { title: Theme.t("Desktop", "Bureau"); sub: "Hyprland " + (root.s.hyprland || "") + Theme.t(" · look: ", " · look : ") + (!root.s.rice || root.s.rice === "base" ? "Jade & Tide" : root.s.rice) }
            SRow { title: Theme.t("Kernel", "Noyau"); sub: root.s.kernel || "—" }
        }
        Group { title: Theme.t("Hardware", "Matériel")
            SRow { first: true; title: Theme.t("Processor", "Processeur"); sub: root.s.cpu || "—" }
            SRow { title: Theme.t("Graphics", "Graphisme"); sub: root.s.gpu ? root.s.gpu + Theme.t(" (through Windows, Direct3D 12)", " (via Windows, Direct3D 12)") : "—" }
            SRow { title: Theme.t("Memory", "Mémoire"); sub: root.s.memory || "—" }
            SRow { title: Theme.t("Disk", "Disque"); sub: root.s.disk || "—" }
        }
    } }
}
